;; calendar-block-aesthetic-optimizer
;; Generates perfect time blocks you'll skip for a vibes-based nap

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-block-not-found (err u201))
(define-constant err-invalid-time (err u202))
(define-constant err-block-overlap (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-already-completed (err u205))

;; Data Variables
(define-data-var block-counter uint u0)
(define-data-var total-planned-minutes uint u0)
(define-data-var total-actual-minutes uint u0)
(define-data-var guilt-metric uint u0)
(define-data-var aesthetic-score-total uint u0)

;; Time block storage
(define-map time-blocks
  { block-id: uint }
  {
    title: (string-utf8 100),
    start-time: uint,
    end-time: uint,
    aesthetic-score: uint,
    importance-level: uint,
    owner: principal,
    status: (string-ascii 15),
    vibes-override: bool,
    procrastination-count: uint,
    created-at: uint
  }
)

;; Reality gap tracking (planned vs actual)
(define-map reality-gaps
  { block-id: uint }
  {
    planned-duration: uint,
    actual-duration: uint,
    gap-percentage: uint,
    excuse-category: (string-ascii 30),
    guilt-points: uint
  }
)

;; Aesthetic evaluation criteria
(define-map aesthetic-criteria
  { criterion-id: uint }
  {
    name: (string-utf8 50),
    weight: uint,
    description: (string-utf8 200)
  }
)

;; User productivity theater statistics
(define-map user-stats
  { user: principal }
  {
    total-blocks-created: uint,
    total-blocks-completed: uint,
    total-blocks-abandoned: uint,
    average-aesthetic-score: uint,
    total-guilt-accumulated: uint,
    longest-planning-streak: uint
  }
)

;; Daily aesthetic layouts
(define-map daily-layouts
  { date: uint, user: principal }
  {
    total-blocks: uint,
    overall-aesthetic: uint,
    completion-rate: uint,
    vibes-rating: uint
  }
)

;; Procrastination patterns
(define-map procrastination-records
  { record-id: uint }
  {
    block-id: uint,
    original-time: uint,
    rescheduled-time: uint,
    reschedule-count: uint,
    reason: (string-utf8 150)
  }
)

;; Read-only functions

(define-read-only (get-time-block (block-id uint))
  (map-get? time-blocks { block-id: block-id })
)

(define-read-only (get-reality-gap (block-id uint))
  (map-get? reality-gaps { block-id: block-id })
)

(define-read-only (get-user-stats (user principal))
  (default-to
    {
      total-blocks-created: u0,
      total-blocks-completed: u0,
      total-blocks-abandoned: u0,
      average-aesthetic-score: u0,
      total-guilt-accumulated: u0,
      longest-planning-streak: u0
    }
    (map-get? user-stats { user: user })
  )
)

(define-read-only (get-block-count)
  (var-get block-counter)
)

(define-read-only (get-total-guilt)
  (var-get guilt-metric)
)

(define-read-only (get-average-aesthetic-score)
  (let
    (
      (total-blocks (var-get block-counter))
      (total-score (var-get aesthetic-score-total))
    )
    (if (is-eq total-blocks u0)
      u0
      (/ total-score total-blocks)
    )
  )
)

(define-read-only (calculate-productivity-guilt (planned uint) (actual uint))
  ;; Calculate guilt based on gap between planned and actual
  (if (>= actual planned)
    u0  ;; No guilt if you somehow exceeded expectations
    (let
      (
        (gap (- planned actual))
        (guilt-multiplier u10)
      )
      (* gap guilt-multiplier)
    )
  )
)

(define-read-only (get-daily-layout (date uint) (user principal))
  (map-get? daily-layouts { date: date, user: user })
)

;; Public functions

(define-public (create-time-block 
  (title (string-utf8 100)) 
  (start-time uint) 
  (end-time uint) 
  (aesthetic-score uint) 
  (importance uint)
  )
  (let
    (
      (new-block-id (+ (var-get block-counter) u1))
      (duration (- end-time start-time))
    )
    ;; Validate time range
    (asserts! (> end-time start-time) err-invalid-time)
    (asserts! (<= aesthetic-score u100) err-invalid-time)
    (asserts! (<= importance u10) err-invalid-time)
    
    ;; Create the perfect time block
    (map-set time-blocks
      { block-id: new-block-id }
      {
        title: title,
        start-time: start-time,
        end-time: end-time,
        aesthetic-score: aesthetic-score,
        importance-level: importance,
        owner: tx-sender,
        status: "planned",
        vibes-override: false,
        procrastination-count: u0,
        created-at: stacks-block-height
      }
    )
    
    ;; Initialize reality gap (spoiler: actual will be zero)
    (map-set reality-gaps
      { block-id: new-block-id }
      {
        planned-duration: duration,
        actual-duration: u0,
        gap-percentage: u100,
        excuse-category: "not-started",
        guilt-points: u0
      }
    )
    
    ;; Update user stats
    (let
      (
        (stats (get-user-stats tx-sender))
      )
      (map-set user-stats
        { user: tx-sender }
        (merge stats {
          total-blocks-created: (+ (get total-blocks-created stats) u1),
          longest-planning-streak: (+ (get longest-planning-streak stats) u1)
        })
      )
    )
    
    ;; Update global metrics
    (var-set block-counter new-block-id)
    (var-set total-planned-minutes (+ (var-get total-planned-minutes) duration))
    (var-set aesthetic-score-total (+ (var-get aesthetic-score-total) aesthetic-score))
    
    (ok new-block-id)
  )
)

(define-public (activate-vibes-override (block-id uint))
  (let
    (
      (block-data (unwrap! (map-get? time-blocks { block-id: block-id }) err-block-not-found))
    )
    ;; Only block owner can override with vibes
    (asserts! (is-eq tx-sender (get owner block-data)) err-unauthorized)
    
    ;; Enable vibes-based decision making
    (map-set time-blocks
      { block-id: block-id }
      (merge block-data {
        vibes-override: true,
        status: "vibing"
      })
    )
    
    (ok true)
  )
)

(define-public (reschedule-block (block-id uint) (new-start uint) (new-end uint) (excuse (string-utf8 150)))
  (let
    (
      (block-data (unwrap! (map-get? time-blocks { block-id: block-id }) err-block-not-found))
      (record-id (+ (var-get block-counter) u1))
    )
    ;; Only owner can procrastinate
    (asserts! (is-eq tx-sender (get owner block-data)) err-unauthorized)
    (asserts! (> new-end new-start) err-invalid-time)
    
    ;; Record procrastination pattern
    (map-set procrastination-records
      { record-id: record-id }
      {
        block-id: block-id,
        original-time: (get start-time block-data),
        rescheduled-time: new-start,
        reschedule-count: (+ (get procrastination-count block-data) u1),
        reason: excuse
      }
    )
    
    ;; Update block with new times
    (map-set time-blocks
      { block-id: block-id }
      (merge block-data {
        start-time: new-start,
        end-time: new-end,
        procrastination-count: (+ (get procrastination-count block-data) u1)
      })
    )
    
    ;; Accumulate guilt
    (var-set guilt-metric (+ (var-get guilt-metric) u15))
    
    (ok true)
  )
)

(define-public (mark-block-completed (block-id uint) (actual-minutes uint))
  (let
    (
      (block-data (unwrap! (map-get? time-blocks { block-id: block-id }) err-block-not-found))
      (gap-data (unwrap! (map-get? reality-gaps { block-id: block-id }) err-block-not-found))
    )
    (asserts! (is-eq tx-sender (get owner block-data)) err-unauthorized)
    (asserts! (not (is-eq (get status block-data) "completed")) err-already-completed)
    
    ;; Update block status
    (map-set time-blocks
      { block-id: block-id }
      (merge block-data {
        status: "completed"
      })
    )
    
    ;; Calculate reality gap
    (let
      (
        (planned (get planned-duration gap-data))
        (gap-pct (if (is-eq planned u0) u0 (/ (* (- planned actual-minutes) u100) planned)))
        (guilt (calculate-productivity-guilt planned actual-minutes))
      )
      (map-set reality-gaps
        { block-id: block-id }
        (merge gap-data {
          actual-duration: actual-minutes,
          gap-percentage: gap-pct,
          excuse-category: "completed",
          guilt-points: guilt
        })
      )
      
      ;; Update global guilt
      (var-set guilt-metric (+ (var-get guilt-metric) guilt))
    )
    
    ;; Update user stats
    (let
      (
        (stats (get-user-stats tx-sender))
      )
      (map-set user-stats
        { user: tx-sender }
        (merge stats {
          total-blocks-completed: (+ (get total-blocks-completed stats) u1)
        })
      )
    )
    
    (var-set total-actual-minutes (+ (var-get total-actual-minutes) actual-minutes))
    
    (ok true)
  )
)

(define-public (abandon-block (block-id uint) (excuse (string-ascii 30)))
  (let
    (
      (block-data (unwrap! (map-get? time-blocks { block-id: block-id }) err-block-not-found))
      (gap-data (unwrap! (map-get? reality-gaps { block-id: block-id }) err-block-not-found))
    )
    (asserts! (is-eq tx-sender (get owner block-data)) err-unauthorized)
    
    ;; Mark as abandoned
    (map-set time-blocks
      { block-id: block-id }
      (merge block-data {
        status: "abandoned"
      })
    )
    
    ;; Maximum guilt for abandonment
    (let
      (
        (planned (get planned-duration gap-data))
        (abandon-guilt (* planned u15))
      )
      (map-set reality-gaps
        { block-id: block-id }
        (merge gap-data {
          actual-duration: u0,
          gap-percentage: u100,
          excuse-category: excuse,
          guilt-points: abandon-guilt
        })
      )
      
      (var-set guilt-metric (+ (var-get guilt-metric) abandon-guilt))
    )
    
    ;; Update user stats
    (let
      (
        (stats (get-user-stats tx-sender))
      )
      (map-set user-stats
        { user: tx-sender }
        (merge stats {
          total-blocks-abandoned: (+ (get total-blocks-abandoned stats) u1),
          total-guilt-accumulated: (+ (get total-guilt-accumulated stats) u1)
        })
      )
    )
    
    (ok true)
  )
)

(define-public (rate-daily-aesthetic (date uint) (vibes uint))
  (let
    (
      (layout (default-to
        { total-blocks: u0, overall-aesthetic: u0, completion-rate: u0, vibes-rating: u0 }
        (map-get? daily-layouts { date: date, user: tx-sender })
      ))
    )
    (asserts! (<= vibes u100) err-invalid-time)
    
    (map-set daily-layouts
      { date: date, user: tx-sender }
      (merge layout {
        vibes-rating: vibes,
        overall-aesthetic: (/ (+ (get overall-aesthetic layout) vibes) u2)
      })
    )
    
    (ok true)
  )
)

(define-public (implement-tomorrow-mode (block-id uint))
  ;; The ultimate procrastination feature
  (let
    (
      (block-data (unwrap! (map-get? time-blocks { block-id: block-id }) err-block-not-found))
      (tomorrow-time (+ (get start-time block-data) u86400)) ;; Add 24 hours
    )
    (asserts! (is-eq tx-sender (get owner block-data)) err-unauthorized)
    
    ;; Reschedule to tomorrow (perpetually)
    (map-set time-blocks
      { block-id: block-id }
      (merge block-data {
        start-time: tomorrow-time,
        end-time: (+ (get end-time block-data) u86400),
        procrastination-count: (+ (get procrastination-count block-data) u1)
      })
    )
    
    ;; Minor guilt for using tomorrow mode
    (var-set guilt-metric (+ (var-get guilt-metric) u5))
    
    (ok true)
  )
)

;; title: calendar-block-aesthetic-optimizer
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

