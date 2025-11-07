;; title: knowledge-capture
;; version: 1.0.0
;; summary: Extracts and stores Q&A pairs from articles and documentation
;; description: A smart contract for capturing knowledge items with questions, answers,
;;              sources, and metadata for spaced repetition learning

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-KNOWLEDGE-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-ALREADY-EXISTS (err u103))
(define-constant ERR-INVALID-DIFFICULTY (err u104))

;; Difficulty levels: 1 = easy, 2 = medium, 3 = hard, 4 = expert
(define-constant MIN-DIFFICULTY u1)
(define-constant MAX-DIFFICULTY u4)

;; data vars
(define-data-var knowledge-item-counter uint u0)
(define-data-var total-items-created uint u0)

;; data maps
;; Main knowledge storage: maps knowledge-id to complete knowledge item
(define-map knowledge-items
  { knowledge-id: uint }
  {
    owner: principal,
    question: (string-ascii 500),
    answer: (string-ascii 1000),
    source: (string-ascii 200),
    topic: (string-ascii 100),
    difficulty: uint,
    created-at: uint,
    last-updated: uint,
    review-count: uint,
    is-active: bool
  }
)

;; Maps user to their knowledge item IDs
(define-map user-knowledge-items
  { owner: principal, index: uint }
  { knowledge-id: uint }
)

;; Track count of items per user
(define-map user-item-count
  { owner: principal }
  { count: uint }
)

;; Maps topic to knowledge item IDs for categorization
(define-map topic-knowledge-items
  { topic: (string-ascii 100), index: uint }
  { knowledge-id: uint }
)

;; Track count of items per topic
(define-map topic-item-count
  { topic: (string-ascii 100) }
  { count: uint }
)

;; public functions

;; Create a new knowledge item
(define-public (create-knowledge-item 
    (question (string-ascii 500))
    (answer (string-ascii 1000))
    (source (string-ascii 200))
    (topic (string-ascii 100))
    (difficulty uint))
  (let
    (
      (knowledge-id (+ (var-get knowledge-item-counter) u1))
      (caller tx-sender)
      (current-height stacks-block-height)
    )
    ;; Validate inputs
    (asserts! (> (len question) u0) ERR-INVALID-INPUT)
    (asserts! (> (len answer) u0) ERR-INVALID-INPUT)
    (asserts! (and (>= difficulty MIN-DIFFICULTY) (<= difficulty MAX-DIFFICULTY)) ERR-INVALID-DIFFICULTY)
    
    ;; Create knowledge item
    (map-set knowledge-items
      { knowledge-id: knowledge-id }
      {
        owner: caller,
        question: question,
        answer: answer,
        source: source,
        topic: topic,
        difficulty: difficulty,
        created-at: current-height,
        last-updated: current-height,
        review-count: u0,
        is-active: true
      }
    )
    
    ;; Add to user's knowledge items
    (let ((user-count (default-to u0 (get count (map-get? user-item-count { owner: caller })))))
      (map-set user-knowledge-items
        { owner: caller, index: user-count }
        { knowledge-id: knowledge-id }
      )
      (map-set user-item-count
        { owner: caller }
        { count: (+ user-count u1) }
      )
    )
    
    ;; Add to topic knowledge items
    (let ((topic-count (default-to u0 (get count (map-get? topic-item-count { topic: topic })))))
      (map-set topic-knowledge-items
        { topic: topic, index: topic-count }
        { knowledge-id: knowledge-id }
      )
      (map-set topic-item-count
        { topic: topic }
        { count: (+ topic-count u1) }
      )
    )
    
    ;; Update counters
    (var-set knowledge-item-counter knowledge-id)
    (var-set total-items-created (+ (var-get total-items-created) u1))
    
    (ok knowledge-id)
  )
)

;; Update an existing knowledge item
(define-public (update-knowledge-item
    (knowledge-id uint)
    (question (string-ascii 500))
    (answer (string-ascii 1000))
    (source (string-ascii 200))
    (difficulty uint))
  (let
    (
      (item (unwrap! (map-get? knowledge-items { knowledge-id: knowledge-id }) ERR-KNOWLEDGE-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq caller (get owner item)) ERR-NOT-AUTHORIZED)
    
    ;; Validate inputs
    (asserts! (> (len question) u0) ERR-INVALID-INPUT)
    (asserts! (> (len answer) u0) ERR-INVALID-INPUT)
    (asserts! (and (>= difficulty MIN-DIFFICULTY) (<= difficulty MAX-DIFFICULTY)) ERR-INVALID-DIFFICULTY)
    
    ;; Update item
    (map-set knowledge-items
      { knowledge-id: knowledge-id }
      (merge item {
        question: question,
        answer: answer,
        source: source,
        difficulty: difficulty,
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Increment review count for a knowledge item
(define-public (increment-review-count (knowledge-id uint))
  (let
    (
      (item (unwrap! (map-get? knowledge-items { knowledge-id: knowledge-id }) ERR-KNOWLEDGE-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq caller (get owner item)) ERR-NOT-AUTHORIZED)
    
    ;; Update review count
    (map-set knowledge-items
      { knowledge-id: knowledge-id }
      (merge item {
        review-count: (+ (get review-count item) u1),
        last-updated: stacks-block-height
      })
    )
    
    (ok (+ (get review-count item) u1))
  )
)

;; Toggle active status of a knowledge item
(define-public (toggle-active-status (knowledge-id uint))
  (let
    (
      (item (unwrap! (map-get? knowledge-items { knowledge-id: knowledge-id }) ERR-KNOWLEDGE-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq caller (get owner item)) ERR-NOT-AUTHORIZED)
    
    ;; Toggle active status
    (map-set knowledge-items
      { knowledge-id: knowledge-id }
      (merge item {
        is-active: (not (get is-active item)),
        last-updated: stacks-block-height
      })
    )
    
    (ok (not (get is-active item)))
  )
)

;; read only functions

;; Get a knowledge item by ID
(define-read-only (get-knowledge-item (knowledge-id uint))
  (ok (map-get? knowledge-items { knowledge-id: knowledge-id }))
)

;; Get knowledge item ID for a user by index
(define-read-only (get-user-knowledge-item-id (owner principal) (index uint))
  (ok (map-get? user-knowledge-items { owner: owner, index: index }))
)

;; Get total count of knowledge items for a user
(define-read-only (get-user-item-count (owner principal))
  (ok (default-to u0 (get count (map-get? user-item-count { owner: owner }))))
)

;; Get knowledge item ID for a topic by index
(define-read-only (get-topic-knowledge-item-id (topic (string-ascii 100)) (index uint))
  (ok (map-get? topic-knowledge-items { topic: topic, index: index }))
)

;; Get total count of knowledge items for a topic
(define-read-only (get-topic-item-count (topic (string-ascii 100)))
  (ok (default-to u0 (get count (map-get? topic-item-count { topic: topic }))))
)

;; Get the current knowledge item counter
(define-read-only (get-knowledge-item-counter)
  (ok (var-get knowledge-item-counter))
)

;; Get total items created
(define-read-only (get-total-items-created)
  (ok (var-get total-items-created))
)

;; Check if a knowledge item exists
(define-read-only (knowledge-item-exists (knowledge-id uint))
  (ok (is-some (map-get? knowledge-items { knowledge-id: knowledge-id })))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok CONTRACT-OWNER)
)

