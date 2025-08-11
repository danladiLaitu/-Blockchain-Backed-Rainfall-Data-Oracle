(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_DATA (err u101))
(define-constant ERR_NOT_FOUND (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))
(define-constant ERR_INSUFFICIENT_FUNDS (err u104))
(define-constant ERR_INVALID_THRESHOLD (err u105))

(define-data-var next-reading-id uint u1)
(define-data-var total-sensors uint u0)
(define-data-var drought-threshold uint u10)
(define-data-var flood-threshold uint u500)

(define-map authorized-sensors principal bool)
(define-map sensor-locations principal {latitude: int, longitude: int, region: (string-ascii 50)})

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

(define-data-var next-claim-id uint u1)

(define-public (register-sensor (sensor principal) (latitude int) (longitude int) (region (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? authorized-sensors sensor)) ERR_ALREADY_EXISTS)
    (map-set authorized-sensors sensor true)
    (map-set sensor-locations sensor {latitude: latitude, longitude: longitude, region: region})
    (var-set total-sensors (+ (var-get total-sensors) u1))
    (ok true)
  )
)

(define-public (submit-rainfall-reading (rainfall-mm uint))
  (let
    (
      (reading-id (var-get next-reading-id))
      (sensor-info (unwrap! (map-get? sensor-locations tx-sender) ERR_UNAUTHORIZED))
    )
    (begin
      (asserts! (default-to false (map-get? authorized-sensors tx-sender)) ERR_UNAUTHORIZED)
      (asserts! (> rainfall-mm u0) ERR_INVALID_DATA)
      (asserts! (<= rainfall-mm u1000) ERR_INVALID_DATA)
      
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
