(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_DATA (err u101))
(define-constant ERR_NOT_FOUND (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))
(define-constant ERR_INSUFFICIENT_FUNDS (err u104))
(define-constant ERR_INVALID_THRESHOLD (err u105))
(define-constant ERR_LOW_REPUTATION (err u106))

(define-data-var next-reading-id uint u1)
(define-data-var total-sensors uint u0)
(define-data-var drought-threshold uint u10)
(define-data-var flood-threshold uint u500)

(define-map authorized-sensors principal bool)
(define-map deactivated-sensors principal bool)
(define-map sensor-locations principal {latitude: int, longitude: int, region: (string-ascii 50)})
(define-map sensor-reputation 
  principal 
  {
    total-readings: uint,
    accurate-readings: uint,
    flagged-readings: uint,
    reputation-score: uint,
    last-reading-time: uint,
    consecutive-normal: uint
  }
)

(define-map rainfall-readings 
  uint 
  {
    sensor: principal,
    timestamp: uint,
    rainfall-mm: uint,
    latitude: int,
    longitude: int,
    region: (string-ascii 50),
    verified: bool
  }
)

(define-map daily-aggregates
  {date: uint, region: (string-ascii 50)}
  {
    total-rainfall: uint,
    reading-count: uint,
    average-rainfall: uint
  }
)

(define-map insurance-policies
  principal
  {
    farmer: principal,
    region: (string-ascii 50),
    coverage-amount: uint,
    premium-paid: uint,
    start-date: uint,
    end-date: uint,
    active: bool
  }
)

(define-map insurance-claims
  uint
  {
    policy-holder: principal,
    claim-amount: uint,
    trigger-type: (string-ascii 20),
    processed: bool,
    approved: bool
  }
)

(define-map sensor-calibration
  principal
  {
    last-calibration: uint,
    calibration-interval: uint
  }
)

(define-map pending-reviews
  uint
  {
    reading-id: uint,
    votes-for: uint,
    votes-against: uint,
    total-voters: uint,
    finalized: bool
  }
)

(define-map review-votes
  {review-id: uint, voter: principal}
  bool
)

(define-data-var next-claim-id uint u1)
(define-data-var next-review-id uint u1)

(define-public (register-sensor (sensor principal) (latitude int) (longitude int) (region (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? authorized-sensors sensor)) ERR_ALREADY_EXISTS)
    (map-set authorized-sensors sensor true)
    (map-set sensor-locations sensor {latitude: latitude, longitude: longitude, region: region})
    (map-set sensor-reputation sensor
      {
        total-readings: u0,
        accurate-readings: u0,
        flagged-readings: u0,
        reputation-score: u100,
        last-reading-time: u0,
        consecutive-normal: u0
      }
    )
    (map-set sensor-calibration sensor
      {
        last-calibration: stacks-block-height,
        calibration-interval: u1008
      }
    )
    (var-set total-sensors (+ (var-get total-sensors) u1))
    (ok true)
  )
)

(define-public (submit-rainfall-reading (rainfall-mm uint))
  (let
    (
      (reading-id (var-get next-reading-id))
      (sensor-info (unwrap! (map-get? sensor-locations tx-sender) ERR_UNAUTHORIZED))
      (calibration-info (unwrap! (map-get? sensor-calibration tx-sender) ERR_UNAUTHORIZED))
    )
    (begin
      (asserts! (default-to false (map-get? authorized-sensors tx-sender)) ERR_UNAUTHORIZED)
      (asserts! (not (default-to false (map-get? deactivated-sensors tx-sender))) ERR_UNAUTHORIZED)
      (asserts! (> rainfall-mm u0) ERR_INVALID_DATA)
      (asserts! (<= rainfall-mm u1000) ERR_INVALID_DATA)
      (asserts! (<= (- stacks-block-height (get last-calibration calibration-info)) (get calibration-interval calibration-info)) ERR_INVALID_DATA)

      (map-set rainfall-readings reading-id
        {
          sensor: tx-sender,
          timestamp: stacks-block-height,
          rainfall-mm: rainfall-mm,
          latitude: (get latitude sensor-info),
          longitude: (get longitude sensor-info),
          region: (get region sensor-info),
          verified: true
        }
      )

      (var-set next-reading-id (+ reading-id u1))
      (unwrap! (update-sensor-reputation tx-sender rainfall-mm (get region sensor-info)) ERR_INVALID_DATA)
      (unwrap! (update-daily-aggregate (get region sensor-info) rainfall-mm) ERR_INVALID_DATA)
      (unwrap! (check-insurance-triggers (get region sensor-info) rainfall-mm) ERR_INVALID_DATA)
      (ok reading-id)
    )
  )
)

(define-private (update-daily-aggregate (region (string-ascii 50)) (rainfall-mm uint))
  (let
    (
      (today (/ stacks-block-height u144))
      (current-aggregate (default-to 
        {total-rainfall: u0, reading-count: u0, average-rainfall: u0}
        (map-get? daily-aggregates {date: today, region: region})
      ))
    )
    (let
      (
        (new-total (+ (get total-rainfall current-aggregate) rainfall-mm))
        (new-count (+ (get reading-count current-aggregate) u1))
        (new-average (/ new-total new-count))
      )
      (map-set daily-aggregates 
        {date: today, region: region}
        {
          total-rainfall: new-total,
          reading-count: new-count,
          average-rainfall: new-average
        }
      )
      (ok true)
    )
  )
)

(define-private (update-sensor-reputation (sensor principal) (rainfall-mm uint) (region (string-ascii 50)))
  (let
    (
      (current-rep (default-to 
        {total-readings: u0, accurate-readings: u0, flagged-readings: u0, reputation-score: u100, last-reading-time: u0, consecutive-normal: u0}
        (map-get? sensor-reputation sensor)
      ))
      (is-anomaly (detect-anomaly sensor rainfall-mm region))
      (time-gap (- stacks-block-height (get last-reading-time current-rep)))
    )
    (let
      (
        (new-total (+ (get total-readings current-rep) u1))
        (new-accurate (if is-anomaly (get accurate-readings current-rep) (+ (get accurate-readings current-rep) u1)))
        (new-flagged (if is-anomaly (+ (get flagged-readings current-rep) u1) (get flagged-readings current-rep)))
        (new-consecutive (if is-anomaly u0 (+ (get consecutive-normal current-rep) u1)))
        (accuracy-rate (if (> new-total u0) (/ (* new-accurate u100) new-total) u100))
        (consecutive-bonus (if (> new-consecutive u10) u5 u0))
        (time-penalty (if (> time-gap u1000) u5 u0))
        (new-score (if (> (+ accuracy-rate consecutive-bonus) time-penalty) (- (+ accuracy-rate consecutive-bonus) time-penalty) u0))
      )
      (map-set sensor-reputation sensor
        {
          total-readings: new-total,
          accurate-readings: new-accurate,
          flagged-readings: new-flagged,
          reputation-score: (if (> new-score u100) u100 new-score),
          last-reading-time: stacks-block-height,
          consecutive-normal: new-consecutive
        }
      )
      (ok true)
    )
  )
)

(define-private (detect-anomaly (sensor principal) (rainfall-mm uint) (region (string-ascii 50)))
  (let
    (
      (today (/ stacks-block-height u144))
      (regional-avg (default-to 
        {total-rainfall: u50, reading-count: u1, average-rainfall: u50}
        (map-get? daily-aggregates {date: today, region: region})
      ))
      (avg-rainfall (get average-rainfall regional-avg))
      (deviation-threshold (+ avg-rainfall u100))
    )
    (or (> rainfall-mm deviation-threshold) (and (> avg-rainfall u20) (is-eq rainfall-mm u0)))
  )
)

(define-public (flag-sensor (sensor principal))
  (let
    (
      (current-rep (unwrap! (map-get? sensor-reputation sensor) ERR_NOT_FOUND))
    )
    (begin
      (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
      (map-set sensor-reputation sensor
        (merge current-rep {
          flagged-readings: (+ (get flagged-readings current-rep) u1),
          reputation-score: (if (> (get reputation-score current-rep) u10) (- (get reputation-score current-rep) u10) u0)
        })
      )
      (ok true)
    )
  )
)

(define-public (reward-sensor (sensor principal))
  (let
    (
      (current-rep (unwrap! (map-get? sensor-reputation sensor) ERR_NOT_FOUND))
    )
    (begin
      (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
      (map-set sensor-reputation sensor
        (merge current-rep {
          accurate-readings: (+ (get accurate-readings current-rep) u5),
          reputation-score: (if (> (+ (get reputation-score current-rep) u5) u100) u100 (+ (get reputation-score current-rep) u5))
        })
      )
      (ok true)
    )
  )
)

(define-public (create-insurance-policy (farmer principal) (region (string-ascii 50)) (coverage-amount uint) (duration-blocks uint))
  (let
    (
      (premium (/ coverage-amount u20))
      (start-date stacks-block-height)
      (end-date (+ start-date duration-blocks))
    )
    (begin
      (asserts! (> coverage-amount u0) ERR_INVALID_DATA)
      (asserts! (> duration-blocks u0) ERR_INVALID_DATA)
      (asserts! (is-none (map-get? insurance-policies farmer)) ERR_ALREADY_EXISTS)
      
      (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
      
      (map-set insurance-policies farmer
        {
          farmer: farmer,
          region: region,
          coverage-amount: coverage-amount,
          premium-paid: premium,
          start-date: start-date,
          end-date: end-date,
          active: true
        }
      )
      (ok true)
    )
  )
)

(define-private (check-insurance-triggers (region (string-ascii 50)) (rainfall-mm uint))
  (let
    (
      (drought-limit (var-get drought-threshold))
      (flood-limit (var-get flood-threshold))
    )
    (begin
      (if (<= rainfall-mm drought-limit)
        (trigger-drought-claims region)
        true
      )
      (if (>= rainfall-mm flood-limit)
        (trigger-flood-claims region)
        true
      )
      (ok true)
    )
  )
)

(define-private (trigger-drought-claims (region (string-ascii 50)))
  true
)

(define-private (trigger-flood-claims (region (string-ascii 50)))
  true
)

(define-public (file-insurance-claim (trigger-type (string-ascii 20)))
  (let
    (
      (policy (unwrap! (map-get? insurance-policies tx-sender) ERR_NOT_FOUND))
      (claim-id (var-get next-claim-id))
    )
    (begin
      (asserts! (get active policy) ERR_INVALID_DATA)
      (asserts! (>= stacks-block-height (get start-date policy)) ERR_INVALID_DATA)
      (asserts! (<= stacks-block-height (get end-date policy)) ERR_INVALID_DATA)
      
      (map-set insurance-claims claim-id
        {
          policy-holder: tx-sender,
          claim-amount: (get coverage-amount policy),
          trigger-type: trigger-type,
          processed: false,
          approved: false
        }
      )
      
      (var-set next-claim-id (+ claim-id u1))
      (ok claim-id)
    )
  )
)

(define-public (process-claim (claim-id uint) (approved bool))
  (let
    (
      (claim (unwrap! (map-get? insurance-claims claim-id) ERR_NOT_FOUND))
    )
    (begin
      (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
      (asserts! (not (get processed claim)) ERR_INVALID_DATA)
      
      (map-set insurance-claims claim-id
        (merge claim {processed: true, approved: approved})
      )
      
      (if approved
        (unwrap! (as-contract (stx-transfer? (get claim-amount claim) tx-sender (get policy-holder claim))) ERR_INSUFFICIENT_FUNDS)
        true
      )
      (ok true)
    )
  )
)

(define-read-only (get-rainfall-reading (reading-id uint))
  (map-get? rainfall-readings reading-id)
)

(define-read-only (get-daily-aggregate (date uint) (region (string-ascii 50)))
  (map-get? daily-aggregates {date: date, region: region})
)

(define-read-only (get-sensor-info (sensor principal))
  (map-get? sensor-locations sensor)
)

(define-read-only (is-sensor-authorized (sensor principal))
  (default-to false (map-get? authorized-sensors sensor))
)

(define-read-only (get-insurance-policy (farmer principal))
  (map-get? insurance-policies farmer)
)

(define-read-only (get-insurance-claim (claim-id uint))
  (map-get? insurance-claims claim-id)
)

(define-read-only (get-contract-stats)
  {
    total-sensors: (var-get total-sensors),
    next-reading-id: (var-get next-reading-id),
    drought-threshold: (var-get drought-threshold),
    flood-threshold: (var-get flood-threshold),
    next-claim-id: (var-get next-claim-id)
  }
)

(define-public (set-thresholds (drought uint) (flood uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (< drought flood) ERR_INVALID_THRESHOLD)
    (var-set drought-threshold drought)
    (var-set flood-threshold flood)
    (ok true)
  )
)

(define-read-only (get-recent-readings (region (string-ascii 50)) (limit uint))
  (let
    (
      (start-id (if (> (var-get next-reading-id) limit) (- (var-get next-reading-id) limit) u1))
    )
    (ok start-id)
  )
)

(define-read-only (get-sensor-reputation (sensor principal))
  (map-get? sensor-reputation sensor)
)

(define-read-only (get-trusted-sensors (min-reputation uint))
  (ok min-reputation)
)

(define-read-only (is-sensor-trusted (sensor principal))
  (let
    (
      (rep (default-to 
        {total-readings: u0, accurate-readings: u0, flagged-readings: u0, reputation-score: u0, last-reading-time: u0, consecutive-normal: u0}
        (map-get? sensor-reputation sensor)
      ))
    )
    (>= (get reputation-score rep) u70)
  )
)

(define-public (require-trusted-sensor (sensor principal))
  (begin
    (asserts! (is-sensor-trusted sensor) ERR_LOW_REPUTATION)
    (ok true)
  )
)

(define-public (deactivate-sensor (sensor principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (default-to false (map-get? authorized-sensors sensor)) ERR_NOT_FOUND)
    (asserts! (is-none (map-get? deactivated-sensors sensor)) ERR_ALREADY_EXISTS)
    (map-set deactivated-sensors sensor true)
    (map-delete authorized-sensors sensor)
    (ok true)
  )
)

(define-public (reactivate-sensor (sensor principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (default-to false (map-get? deactivated-sensors sensor)) ERR_NOT_FOUND)
    (asserts! (is-none (map-get? authorized-sensors sensor)) ERR_ALREADY_EXISTS)
    (map-set authorized-sensors sensor true)
    (map-delete deactivated-sensors sensor)
    (ok true)
  )
)

(define-read-only (is-sensor-deactivated (sensor principal))
  (default-to false (map-get? deactivated-sensors sensor))
)

(define-public (calibrate-sensor (sensor principal) (new-interval uint))
  (let
    (
      (calibration-info (unwrap! (map-get? sensor-calibration sensor) ERR_NOT_FOUND))
    )
    (begin
      (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
      (asserts! (> new-interval u0) ERR_INVALID_DATA)
      (map-set sensor-calibration sensor
        {
          last-calibration: stacks-block-height,
          calibration-interval: new-interval
        }
      )
      (ok true)
    )
  )
)
(define-public (request-peer-review (reading-id uint))
  (begin
    (asserts! (is-sensor-trusted tx-sender) ERR_LOW_REPUTATION)
    (asserts! (is-some (map-get? rainfall-readings reading-id)) ERR_NOT_FOUND)
    (let ((review-id (var-get next-review-id)))
      (map-set pending-reviews review-id {reading-id: reading-id, votes-for: u0, votes-against: u0, total-voters: u0, finalized: false})
      (var-set next-review-id (+ review-id u1))
      (ok review-id)
    )
  )
)
(define-public (vote-on-review (review-id uint) (vote bool))
  (let ((review (unwrap! (map-get? pending-reviews review-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (is-sensor-trusted tx-sender) ERR_LOW_REPUTATION)
      (asserts! (not (get finalized review)) ERR_INVALID_DATA)
      (asserts! (is-none (map-get? review-votes {review-id: review-id, voter: tx-sender})) ERR_ALREADY_EXISTS)
      (map-set review-votes {review-id: review-id, voter: tx-sender} vote)
      (map-set pending-reviews review-id
        (merge review {
          votes-for: (if vote (+ (get votes-for review) u1) (get votes-for review)),
          votes-against: (if vote (get votes-against review) (+ (get votes-against review) u1)),
          total-voters: (+ (get total-voters review) u1)
        })
      )
      (ok true)
    )
  )
)
(define-public (finalize-review (review-id uint))
  (let ((review (unwrap! (map-get? pending-reviews review-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (not (get finalized review)) ERR_INVALID_DATA)
      (asserts! (>= (get total-voters review) u3) ERR_INVALID_DATA)
      (let ((approved (> (get votes-for review) (get votes-against review))))
        (map-set pending-reviews review-id (merge review {finalized: true}))
        (if approved
          (let ((reading (unwrap! (map-get? rainfall-readings (get reading-id review)) ERR_NOT_FOUND)))
            (map-set rainfall-readings (get reading-id review) (merge reading {verified: true}))
          )
          true
        )
        (ok approved)
      )
    )
  )
)

(define-read-only (get-sensor-calibration (sensor principal))
  (map-get? sensor-calibration sensor)
)
