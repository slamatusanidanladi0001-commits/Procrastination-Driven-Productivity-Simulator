;; color-coded-label-meaning-negotiator
;; A contract that argues with itself about whether 'urgent' should be red or blazing-red

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-label-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-invalid-color (err u103))
(define-constant err-debate-closed (err u104))
(define-constant err-unauthorized (err u105))

;; Data Variables
(define-data-var label-counter uint u0)
(define-data-var vote-counter uint u0)
(define-data-var debate-intensity-score uint u0)

;; Color codes for different urgency levels
(define-map urgency-colors
  { level: (string-ascii 20) }
  { hex-code: (string-ascii 7), votes-for: uint, votes-against: uint }
)

;; Label storage with debate metadata
(define-map labels
  { label-id: uint }
  {
    name: (string-utf8 50),
    current-color: (string-ascii 7),
    proposed-color: (string-ascii 7),
    creator: principal,
    debate-status: (string-ascii 10),
    total-debates: uint,
    psychological-impact: uint,
    created-at: uint
  }
)

;; Vote tracking for color debates
(define-map color-votes
  { vote-id: uint }
  {
    label-id: uint,
    voter: principal,
    color-preference: (string-ascii 7),
    reasoning: (string-utf8 200),
    intensity: uint,
    timestamp: uint
  }
)

;; Track which users voted on which labels
(define-map user-votes
  { voter: principal, label-id: uint }
  { has-voted: bool, vote-id: uint }
)

;; Arguments for color psychology
(define-map color-arguments
  { argument-id: uint }
  {
    color: (string-ascii 7),
    argument-text: (string-utf8 300),
    persuasiveness-score: uint,
    submitted-by: principal
  }
)

;; Debate statistics
(define-map debate-stats
  { label-id: uint }
  {
    total-participants: uint,
    consensus-percentage: uint,
    debate-duration: uint,
    final-decision: (string-ascii 20)
  }
)

;; Read-only functions

(define-read-only (get-label (label-id uint))
  (map-get? labels { label-id: label-id })
)

(define-read-only (get-vote (vote-id uint))
  (map-get? color-votes { vote-id: vote-id })
)

(define-read-only (has-user-voted (voter principal) (label-id uint))
  (default-to 
    { has-voted: false, vote-id: u0 }
    (map-get? user-votes { voter: voter, label-id: label-id })
  )
)

(define-read-only (get-debate-intensity)
  (var-get debate-intensity-score)
)

(define-read-only (get-label-count)
  (var-get label-counter)
)

(define-read-only (get-urgency-color (level (string-ascii 20)))
  (map-get? urgency-colors { level: level })
)

(define-read-only (get-debate-stats (label-id uint))
  (map-get? debate-stats { label-id: label-id })
)

(define-read-only (calculate-psychological-impact (color (string-ascii 7)))
  ;; Simple algorithm: lighter colors = lower impact
  ;; This is a placeholder - in reality it never decides
  (let ((color-value (len color)))
    (if (> color-value u5)
      u85
      u45
    )
  )
)

;; Public functions

(define-public (create-label (name (string-utf8 50)) (initial-color (string-ascii 7)) (psych-impact uint))
  (let
    (
      (new-label-id (+ (var-get label-counter) u1))
    )
    (asserts! (> (len initial-color) u0) err-invalid-color)
    
    (map-set labels
      { label-id: new-label-id }
      {
        name: name,
        current-color: initial-color,
        proposed-color: initial-color,
        creator: tx-sender,
        debate-status: "active",
        total-debates: u0,
        psychological-impact: psych-impact,
        created-at: stacks-block-height
      }
    )
    
    ;; Initialize debate stats
    (map-set debate-stats
      { label-id: new-label-id }
      {
        total-participants: u0,
        consensus-percentage: u0,
        debate-duration: u0,
        final-decision: "undecided"
      }
    )
    
    (var-set label-counter new-label-id)
    (ok new-label-id)
  )
)

(define-public (propose-color-change (label-id uint) (new-color (string-ascii 7)))
  (let
    (
      (label-data (unwrap! (map-get? labels { label-id: label-id }) err-label-not-found))
    )
    (asserts! (> (len new-color) u0) err-invalid-color)
    
    ;; Update label with proposed color
    (map-set labels
      { label-id: label-id }
      (merge label-data { 
        proposed-color: new-color,
        total-debates: (+ (get total-debates label-data) u1)
      })
    )
    
    ;; Increase debate intensity
    (var-set debate-intensity-score (+ (var-get debate-intensity-score) u10))
    
    (ok true)
  )
)

(define-public (vote-on-color (label-id uint) (preferred-color (string-ascii 7)) (reasoning (string-utf8 200)) (vote-intensity uint))
  (let
    (
      (new-vote-id (+ (var-get vote-counter) u1))
      (label-data (unwrap! (map-get? labels { label-id: label-id }) err-label-not-found))
      (user-vote-status (has-user-voted tx-sender label-id))
    )
    ;; Check if user already voted
    (asserts! (not (get has-voted user-vote-status)) err-already-voted)
    
    ;; Check if debate is still active
    (asserts! (is-eq (get debate-status label-data) "active") err-debate-closed)
    
    ;; Record the vote
    (map-set color-votes
      { vote-id: new-vote-id }
      {
        label-id: label-id,
        voter: tx-sender,
        color-preference: preferred-color,
        reasoning: reasoning,
        intensity: vote-intensity,
        timestamp: stacks-block-height
      }
    )
    
    ;; Mark user as voted
    (map-set user-votes
      { voter: tx-sender, label-id: label-id }
      { has-voted: true, vote-id: new-vote-id }
    )
    
    ;; Update debate stats
    (let
      (
        (stats (unwrap! (map-get? debate-stats { label-id: label-id }) err-label-not-found))
      )
      (map-set debate-stats
        { label-id: label-id }
        (merge stats {
          total-participants: (+ (get total-participants stats) u1)
        })
      )
    )
    
    (var-set vote-counter new-vote-id)
    (var-set debate-intensity-score (+ (var-get debate-intensity-score) vote-intensity))
    
    (ok new-vote-id)
  )
)

(define-public (submit-color-argument (color (string-ascii 7)) (argument (string-utf8 300)) (persuasion-score uint))
  (let
    (
      (argument-id (+ (var-get vote-counter) u1))
    )
    (map-set color-arguments
      { argument-id: argument-id }
      {
        color: color,
        argument-text: argument,
        persuasiveness-score: persuasion-score,
        submitted-by: tx-sender
      }
    )
    
    (ok argument-id)
  )
)

(define-public (escalate-debate (label-id uint) (escalation-level uint))
  (let
    (
      (label-data (unwrap! (map-get? labels { label-id: label-id }) err-label-not-found))
    )
    ;; Only allow escalation if debate is active
    (asserts! (is-eq (get debate-status label-data) "active") err-debate-closed)
    
    ;; Increase debate intensity dramatically
    (var-set debate-intensity-score (+ (var-get debate-intensity-score) (* escalation-level u25)))
    
    ;; Update label debate count
    (map-set labels
      { label-id: label-id }
      (merge label-data {
        total-debates: (+ (get total-debates label-data) escalation-level)
      })
    )
    
    (ok true)
  )
)

(define-public (close-debate (label-id uint) (final-color (string-ascii 7)))
  (let
    (
      (label-data (unwrap! (map-get? labels { label-id: label-id }) err-label-not-found))
    )
    ;; Only creator or contract owner can close debate
    (asserts! 
      (or (is-eq tx-sender (get creator label-data)) (is-eq tx-sender contract-owner))
      err-unauthorized
    )
    
    ;; Update label with final decision (though it never really settles)
    (map-set labels
      { label-id: label-id }
      (merge label-data {
        current-color: final-color,
        debate-status: "closed"
      })
    )
    
    ;; Update debate stats with final decision
    (let
      (
        (stats (unwrap! (map-get? debate-stats { label-id: label-id }) err-label-not-found))
      )
      (map-set debate-stats
        { label-id: label-id }
        (merge stats {
          final-decision: "tentative",
          debate-duration: (- stacks-block-height (get created-at label-data))
        })
      )
    )
    
    (ok true)
  )
)

(define-public (reopen-debate (label-id uint))
  (let
    (
      (label-data (unwrap! (map-get? labels { label-id: label-id }) err-label-not-found))
    )
    ;; Anyone can reopen because consensus is impossible
    (map-set labels
      { label-id: label-id }
      (merge label-data {
        debate-status: "active",
        total-debates: (+ (get total-debates label-data) u1)
      })
    )
    
    (ok true)
  )
)

;; title: color-coded-label-meaning-negotiator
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

