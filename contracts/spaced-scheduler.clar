;; title: spaced-scheduler
;; version: 1.0.0
;; summary: Schedules reviews using adaptive spaced repetition intervals
;; description: A smart contract that implements spaced repetition scheduling algorithms
;;              to optimize learning retention through adaptive interval calculation

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-REVIEW-NOT-FOUND (err u201))
(define-constant ERR-INVALID-INPUT (err u202))
(define-constant ERR-REVIEW-NOT-DUE (err u203))
(define-constant ERR-INVALID-PERFORMANCE (err u204))

;; Base intervals in blocks (approximating days with ~144 blocks per day)
(define-constant INTERVAL-LEVEL-1 u144)   ;; 1 day
(define-constant INTERVAL-LEVEL-2 u432)   ;; 3 days
(define-constant INTERVAL-LEVEL-3 u1008)  ;; 7 days
(define-constant INTERVAL-LEVEL-4 u2016)  ;; 14 days
(define-constant INTERVAL-LEVEL-5 u4320)  ;; 30 days

;; Performance multipliers (in basis points, 10000 = 1.0x)
(define-constant MULTIPLIER-POOR u5000)      ;; 0.5x - struggled
(define-constant MULTIPLIER-FAIR u7500)      ;; 0.75x - partial recall
(define-constant MULTIPLIER-GOOD u10000)     ;; 1.0x - correct
(define-constant MULTIPLIER-EXCELLENT u15000) ;; 1.5x - easy recall

;; Performance levels: 1 = poor, 2 = fair, 3 = good, 4 = excellent
(define-constant MIN-PERFORMANCE u1)
(define-constant MAX-PERFORMANCE u4)

;; data vars
(define-data-var review-schedule-counter uint u0)
(define-data-var total-reviews-completed uint u0)
(define-data-var total-schedules-created uint u0)

;; data maps
;; Review schedule for knowledge items
(define-map review-schedules
  { schedule-id: uint }
  {
    user: principal,
    knowledge-id: uint,
    current-interval: uint,
    next-review-block: uint,
    review-number: uint,
    last-performance: uint,
    total-reviews: uint,
    correct-reviews: uint,
    created-at: uint,
    last-reviewed: uint,
    is-active: bool
  }
)

;; Map knowledge items to their schedule IDs
(define-map knowledge-schedule-map
  { user: principal, knowledge-id: uint }
  { schedule-id: uint }
)

;; Track user's due reviews by index
(define-map user-due-reviews
  { user: principal, index: uint }
  { schedule-id: uint }
)

;; Track count of due reviews per user
(define-map user-due-review-count
  { user: principal }
  { count: uint }
)

;; Review history for analytics
(define-map review-history
  { schedule-id: uint, review-index: uint }
  {
    reviewed-at: uint,
    performance: uint,
    interval-used: uint,
    next-interval: uint
  }
)

;; public functions

;; Create a new review schedule for a knowledge item
(define-public (create-review-schedule (knowledge-id uint))
  (let
    (
      (schedule-id (+ (var-get review-schedule-counter) u1))
      (caller tx-sender)
      (current-height stacks-block-height)
      (next-review (+ current-height INTERVAL-LEVEL-1))
    )
    ;; Check if schedule already exists for this knowledge item
    (asserts! (is-none (map-get? knowledge-schedule-map { user: caller, knowledge-id: knowledge-id })) 
              (err u205)) ;; ERR-SCHEDULE-EXISTS
    
    ;; Create schedule
    (map-set review-schedules
      { schedule-id: schedule-id }
      {
        user: caller,
        knowledge-id: knowledge-id,
        current-interval: INTERVAL-LEVEL-1,
        next-review-block: next-review,
        review-number: u0,
        last-performance: u0,
        total-reviews: u0,
        correct-reviews: u0,
        created-at: current-height,
        last-reviewed: u0,
        is-active: true
      }
    )
    
    ;; Map knowledge item to schedule
    (map-set knowledge-schedule-map
      { user: caller, knowledge-id: knowledge-id }
      { schedule-id: schedule-id }
    )
    
    ;; Update counters
    (var-set review-schedule-counter schedule-id)
    (var-set total-schedules-created (+ (var-get total-schedules-created) u1))
    
    (ok schedule-id)
  )
)

;; Complete a review and update the schedule
(define-public (complete-review (schedule-id uint) (performance uint))
  (let
    (
      (schedule (unwrap! (map-get? review-schedules { schedule-id: schedule-id }) ERR-REVIEW-NOT-FOUND))
      (caller tx-sender)
      (current-height stacks-block-height)
    )
    ;; Verify ownership
    (asserts! (is-eq caller (get user schedule)) ERR-NOT-AUTHORIZED)
    
    ;; Validate performance
    (asserts! (and (>= performance MIN-PERFORMANCE) (<= performance MAX-PERFORMANCE)) ERR-INVALID-PERFORMANCE)
    
    ;; Check if review is due
    (asserts! (<= (get next-review-block schedule) current-height) ERR-REVIEW-NOT-DUE)
    
    ;; Calculate next interval
    (let
      (
        (new-interval (calculate-next-interval 
                        (get current-interval schedule) 
                        (get review-number schedule)
                        performance))
        (next-review (+ current-height new-interval))
        (new-review-number (+ (get review-number schedule) u1))
        (new-correct-count (if (>= performance u3) 
                              (+ (get correct-reviews schedule) u1)
                              (get correct-reviews schedule)))
      )
      ;; Record review in history
      (map-set review-history
        { schedule-id: schedule-id, review-index: new-review-number }
        {
          reviewed-at: current-height,
          performance: performance,
          interval-used: (get current-interval schedule),
          next-interval: new-interval
        }
      )
      
      ;; Update schedule
      (map-set review-schedules
        { schedule-id: schedule-id }
        (merge schedule {
          current-interval: new-interval,
          next-review-block: next-review,
          review-number: new-review-number,
          last-performance: performance,
          total-reviews: (+ (get total-reviews schedule) u1),
          correct-reviews: new-correct-count,
          last-reviewed: current-height
        })
      )
      
      ;; Update global counter
      (var-set total-reviews-completed (+ (var-get total-reviews-completed) u1))
      
      (ok { next-review-block: next-review, interval: new-interval })
    )
  )
)

;; Toggle active status of a review schedule
(define-public (toggle-schedule-status (schedule-id uint))
  (let
    (
      (schedule (unwrap! (map-get? review-schedules { schedule-id: schedule-id }) ERR-REVIEW-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq caller (get user schedule)) ERR-NOT-AUTHORIZED)
    
    ;; Toggle status
    (map-set review-schedules
      { schedule-id: schedule-id }
      (merge schedule {
        is-active: (not (get is-active schedule))
      })
    )
    
    (ok (not (get is-active schedule)))
  )
)

;; Reset a review schedule (start over)
(define-public (reset-schedule (schedule-id uint))
  (let
    (
      (schedule (unwrap! (map-get? review-schedules { schedule-id: schedule-id }) ERR-REVIEW-NOT-FOUND))
      (caller tx-sender)
      (current-height stacks-block-height)
    )
    ;; Verify ownership
    (asserts! (is-eq caller (get user schedule)) ERR-NOT-AUTHORIZED)
    
    ;; Reset schedule
    (map-set review-schedules
      { schedule-id: schedule-id }
      (merge schedule {
        current-interval: INTERVAL-LEVEL-1,
        next-review-block: (+ current-height INTERVAL-LEVEL-1),
        review-number: u0,
        last-performance: u0,
        total-reviews: u0,
        correct-reviews: u0,
        last-reviewed: u0
      })
    )
    
    (ok true)
  )
)

;; read only functions

;; Get a review schedule by ID
(define-read-only (get-review-schedule (schedule-id uint))
  (ok (map-get? review-schedules { schedule-id: schedule-id }))
)

;; Get schedule ID for a knowledge item
(define-read-only (get-schedule-by-knowledge-id (user principal) (knowledge-id uint))
  (ok (map-get? knowledge-schedule-map { user: user, knowledge-id: knowledge-id }))
)

;; Check if a review is due
(define-read-only (is-review-due (schedule-id uint))
  (match (map-get? review-schedules { schedule-id: schedule-id })
    schedule (ok (<= (get next-review-block schedule) stacks-block-height))
    (ok false)
  )
)

;; Get review history entry
(define-read-only (get-review-history (schedule-id uint) (review-index uint))
  (ok (map-get? review-history { schedule-id: schedule-id, review-index: review-index }))
)

;; Get success rate for a schedule
(define-read-only (get-success-rate (schedule-id uint))
  (match (map-get? review-schedules { schedule-id: schedule-id })
    schedule 
      (if (> (get total-reviews schedule) u0)
        (ok (/ (* (get correct-reviews schedule) u10000) (get total-reviews schedule)))
        (ok u0)
      )
    ERR-REVIEW-NOT-FOUND
  )
)

;; Get total reviews completed globally
(define-read-only (get-total-reviews-completed)
  (ok (var-get total-reviews-completed))
)

;; Get total schedules created
(define-read-only (get-total-schedules-created)
  (ok (var-get total-schedules-created))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok CONTRACT-OWNER)
)

;; private functions

;; Calculate next interval based on current interval, review count, and performance
(define-private (calculate-next-interval (current-interval uint) (review-number uint) (performance uint))
  (let
    (
      (base-interval (get-base-interval review-number))
      (multiplier (get-performance-multiplier performance))
      (adjusted-interval (/ (* base-interval multiplier) u10000))
    )
    ;; Ensure minimum interval of 1 block
    (if (> adjusted-interval u0)
      adjusted-interval
      u1
    )
  )
)

;; Get base interval based on review number
(define-private (get-base-interval (review-number uint))
  (if (<= review-number u0)
    INTERVAL-LEVEL-1
    (if (is-eq review-number u1)
      INTERVAL-LEVEL-2
      (if (is-eq review-number u2)
        INTERVAL-LEVEL-3
        (if (is-eq review-number u3)
          INTERVAL-LEVEL-4
          (if (>= review-number u4)
            INTERVAL-LEVEL-5
            INTERVAL-LEVEL-1
          )
        )
      )
    )
  )
)

;; Get performance multiplier based on performance level
(define-private (get-performance-multiplier (performance uint))
  (if (is-eq performance u1)
    MULTIPLIER-POOR
    (if (is-eq performance u2)
      MULTIPLIER-FAIR
      (if (is-eq performance u3)
        MULTIPLIER-GOOD
        (if (is-eq performance u4)
          MULTIPLIER-EXCELLENT
          MULTIPLIER-GOOD
        )
      )
    )
  )
)

