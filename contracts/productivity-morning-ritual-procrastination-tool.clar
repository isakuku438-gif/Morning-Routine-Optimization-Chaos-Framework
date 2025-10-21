;; title: productivity-morning-ritual-procrastination-tool
;; version: 1.0.0
;; summary: Creates 47-step morning routines that require waking up at 4am to complete by noon
;; description: Manages ritual complexity, time allocation, and tracks procrastination patterns

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-ROUTINE-TOO-COMPLEX (err u403))
(define-constant ERR-TIME-INSUFFICIENT (err u405))
(define-constant MAX-RITUAL-STEPS u47)
(define-constant OPTIMAL-WAKE-TIME u240) ;; 4am in minutes from midnight
(define-constant COMPLETION-DEADLINE u720) ;; noon in minutes from midnight
(define-constant BASE-COMPLEXITY-SCORE u10)
(define-constant PROCRASTINATION-MULTIPLIER u3)
(define-constant PRODUCTIVITY-BONUS u25)

;; data variables
(define-data-var total-ritual-creators uint u0)
(define-data-var total-rituals-created uint u0)
(define-data-var average-complexity uint u0)
(define-data-var global-procrastination-score uint u0)
(define-data-var ritual-success-rate uint u0)

;; data maps
(define-map user-ritual-profiles
  { user: principal }
  {
    current-ritual-id: uint,
    total-rituals-created: uint,
    completed-rituals: uint,
    average-wake-time: uint,
    max-complexity-achieved: uint,
    total-procrastination-time: uint,
    productivity-score: uint,
    is-morning-person: bool
  }
)

(define-map morning-rituals
  { ritual-id: uint, user: principal }
  {
    ritual-name: (string-ascii 50),
    total-steps: uint,
    estimated-duration: uint,
    actual-duration: uint,
    complexity-score: uint,
    required-wake-time: uint,
    completion-rate: uint,
    created-at: uint,
    last-updated: uint,
    is-active: bool
  }
)

(define-map ritual-steps
  { ritual-id: uint, step-number: uint, user: principal }
  {
    step-description: (string-ascii 100),
    estimated-time: uint,
    actual-time: uint,
    difficulty-level: uint,
    procrastination-factor: uint,
    completion-status: bool,
    optimization-attempts: uint
  }
)

(define-map daily-ritual-logs
  { user: principal, date: uint }
  {
    ritual-id: uint,
    planned-start-time: uint,
    actual-start-time: uint,
    steps-completed: uint,
    total-steps: uint,
    procrastination-minutes: uint,
    productivity-rating: uint,
    goal-achievement: bool,
    notes: (string-ascii 200)
  }
)

(define-map optimization-attempts
  { user: principal, attempt-id: uint }
  {
    original-ritual-id: uint,
    optimization-type: (string-ascii 30),
    complexity-change: uint,
    time-change: uint,
    success-prediction: uint,
    actual-outcome: uint,
    learning-points: (string-ascii 150)
  }
)

;; public functions
(define-public (register-ritual-creator)
  (let ((caller tx-sender))
    (asserts! (is-none (map-get? user-ritual-profiles { user: caller })) ERR-INVALID-INPUT)
    (map-set user-ritual-profiles
      { user: caller }
      {
        current-ritual-id: u0,
        total-rituals-created: u0,
        completed-rituals: u0,
        average-wake-time: u360, ;; Default 6am
        max-complexity-achieved: u0,
        total-procrastination-time: u0,
        productivity-score: u50,
        is-morning-person: false
      }
    )
    (var-set total-ritual-creators (+ (var-get total-ritual-creators) u1))
    (ok "Ritual creator registered successfully")
  )
)

(define-public (create-morning-ritual (ritual-name (string-ascii 50)) (steps uint) (duration uint))
  (let (
    (caller tx-sender)
    (ritual-id (+ (var-get total-rituals-created) u1))
    (current-time stacks-block-height)
    (complexity (calculate-complexity-score steps duration))
    (required-wake (calculate-required-wake-time duration))
  )
    (asserts! (<= steps MAX-RITUAL-STEPS) ERR-ROUTINE-TOO-COMPLEX)
    (asserts! (> steps u0) ERR-INVALID-INPUT)
    (asserts! (> duration u0) ERR-INVALID-INPUT)
    
    (map-set morning-rituals
      { ritual-id: ritual-id, user: caller }
      {
        ritual-name: ritual-name,
        total-steps: steps,
        estimated-duration: duration,
        actual-duration: u0,
        complexity-score: complexity,
        required-wake-time: required-wake,
        completion-rate: u0,
        created-at: current-time,
        last-updated: current-time,
        is-active: true
      }
    )
    
    ;; Update user profile
    (match (map-get? user-ritual-profiles { user: caller })
      user-data
      (begin
        (map-set user-ritual-profiles
          { user: caller }
          (merge user-data {
            current-ritual-id: ritual-id,
            total-rituals-created: (+ (get total-rituals-created user-data) u1),
            max-complexity-achieved: (if (> complexity (get max-complexity-achieved user-data))
                                        complexity
                                        (get max-complexity-achieved user-data))
          })
        )
        true
      )
      false
    )
    
    (var-set total-rituals-created ritual-id)
    (ok ritual-id)
  )
)

(define-public (add-ritual-step (ritual-id uint) (step-num uint) (description (string-ascii 100)) (time-estimate uint) (difficulty uint))
  (let ((caller tx-sender))
    (asserts! (<= difficulty u10) ERR-INVALID-INPUT)
    (asserts! (> time-estimate u0) ERR-INVALID-INPUT)
    (asserts! (is-some (map-get? morning-rituals { ritual-id: ritual-id, user: caller })) ERR-NOT-FOUND)
    
    (map-set ritual-steps
      { ritual-id: ritual-id, step-number: step-num, user: caller }
      {
        step-description: description,
        estimated-time: time-estimate,
        actual-time: u0,
        difficulty-level: difficulty,
        procrastination-factor: (calculate-procrastination-factor difficulty),
        completion-status: false,
        optimization-attempts: u0
      }
    )
    
    (ok "Ritual step added successfully")
  )
)

(define-public (start-daily-ritual (ritual-id uint) (planned-start uint))
  (let (
    (caller tx-sender)
    (current-time stacks-block-height)
    (date (/ current-time u86400)) ;; Convert to day number
  )
    (asserts! (is-some (map-get? morning-rituals { ritual-id: ritual-id, user: caller })) ERR-NOT-FOUND)
    
    (map-set daily-ritual-logs
      { user: caller, date: date }
      {
        ritual-id: ritual-id,
        planned-start-time: planned-start,
        actual-start-time: current-time,
        steps-completed: u0,
        total-steps: u0,
        procrastination-minutes: (calculate-procrastination-delay planned-start current-time),
        productivity-rating: u0,
        goal-achievement: false,
        notes: ""
      }
    )
    
    (ok "Daily ritual started")
  )
)

(define-public (complete-ritual-step (ritual-id uint) (step-num uint) (actual-time uint))
  (let ((caller tx-sender))
    (match (map-get? ritual-steps { ritual-id: ritual-id, step-number: step-num, user: caller })
      step-data
      (begin
        (map-set ritual-steps
          { ritual-id: ritual-id, step-number: step-num, user: caller }
          (merge step-data {
            actual-time: actual-time,
            completion-status: true
          })
        )
        
        ;; Update daily log
        (update-daily-progress caller ritual-id)
        
        (ok "Step completed successfully")
      )
      ERR-NOT-FOUND
    )
  )
)

(define-public (optimize-ritual (ritual-id uint) (optimization-type (string-ascii 30)))
  (let (
    (caller tx-sender)
    (attempt-id (+ u1 (get-user-optimization-attempts caller)))
  )
    (asserts! (is-some (map-get? morning-rituals { ritual-id: ritual-id, user: caller })) ERR-NOT-FOUND)
    
    (map-set optimization-attempts
      { user: caller, attempt-id: attempt-id }
      {
        original-ritual-id: ritual-id,
        optimization-type: optimization-type,
        complexity-change: u0,
        time-change: u0,
        success-prediction: u50, ;; Default 50% prediction
        actual-outcome: u0,
        learning-points: ""
      }
    )
    
    (ok "Optimization attempt recorded")
  )
)

(define-public (log-ritual-completion (ritual-id uint) (productivity-rating uint) (notes (string-ascii 200)))
  (let (
    (caller tx-sender)
    (current-time stacks-block-height)
    (date (/ current-time u86400))
  )
    (asserts! (<= productivity-rating u10) ERR-INVALID-INPUT)
    
    (match (map-get? daily-ritual-logs { user: caller, date: date })
      log-data
      (begin
        (map-set daily-ritual-logs
          { user: caller, date: date }
          (merge log-data {
            productivity-rating: productivity-rating,
            goal-achievement: (>= productivity-rating u7),
            notes: notes
          })
        )
        
        ;; Update user profile
        (update-user-productivity-score caller productivity-rating)
        
        (ok "Ritual completion logged")
      )
      ERR-NOT-FOUND
    )
  )
)

;; read-only functions
(define-read-only (get-user-profile (user principal))
  (map-get? user-ritual-profiles { user: user })
)

(define-read-only (get-morning-ritual (ritual-id uint) (user principal))
  (map-get? morning-rituals { ritual-id: ritual-id, user: user })
)

(define-read-only (get-ritual-step (ritual-id uint) (step-num uint) (user principal))
  (map-get? ritual-steps { ritual-id: ritual-id, step-number: step-num, user: user })
)

(define-read-only (get-daily-log (user principal) (date uint))
  (map-get? daily-ritual-logs { user: user, date: date })
)

(define-read-only (get-global-ritual-stats)
  {
    total-creators: (var-get total-ritual-creators),
    total-rituals: (var-get total-rituals-created),
    average-complexity: (var-get average-complexity),
    global-procrastination: (var-get global-procrastination-score),
    success-rate: (var-get ritual-success-rate)
  }
)

(define-read-only (calculate-ritual-feasibility (steps uint) (duration uint) (wake-time uint))
  (let (
    (available-time (- COMPLETION-DEADLINE wake-time))
    (complexity (calculate-complexity-score steps duration))
    (feasibility-score (if (>= available-time duration)
                        (- u100 (/ (* complexity u100) u50))
                        u0))
  )
    {
      available-time: available-time,
      required-time: duration,
      complexity-score: complexity,
      feasibility-percentage: feasibility-score,
      recommended-wake-time: (calculate-required-wake-time duration)
    }
  )
)

;; private functions
(define-private (calculate-complexity-score (steps uint) (duration uint))
  (let (
    (step-complexity (* steps BASE-COMPLEXITY-SCORE))
    (time-pressure (/ duration u10))
  )
    (+ step-complexity time-pressure)
  )
)

(define-private (calculate-required-wake-time (duration uint))
  (let ((required-time (+ duration u60))) ;; Add 1 hour buffer
    (if (<= required-time (- COMPLETION-DEADLINE OPTIMAL-WAKE-TIME))
      OPTIMAL-WAKE-TIME
      (- COMPLETION-DEADLINE required-time)
    )
  )
)

(define-private (calculate-procrastination-factor (difficulty uint))
  (* difficulty PROCRASTINATION-MULTIPLIER)
)

(define-private (calculate-procrastination-delay (planned uint) (actual uint))
  (if (> actual planned)
    (- actual planned)
    u0
  )
)

(define-private (update-daily-progress (user principal) (ritual-id uint))
  (let (
    (current-time stacks-block-height)
    (date (/ current-time u86400))
  )
    (match (map-get? daily-ritual-logs { user: user, date: date })
      log-data
      (map-set daily-ritual-logs
        { user: user, date: date }
        (merge log-data {
          steps-completed: (+ (get steps-completed log-data) u1)
        })
      )
      false
    )
  )
)

(define-private (update-user-productivity-score (user principal) (rating uint))
  (match (map-get? user-ritual-profiles { user: user })
    user-data
    (let (
      (current-score (get productivity-score user-data))
      (new-score (/ (+ current-score rating) u2))
    )
      (map-set user-ritual-profiles
        { user: user }
        (merge user-data {
          productivity-score: new-score,
          is-morning-person: (>= new-score u70)
        })
      )
    )
    false
  )
)

(define-private (get-user-optimization-attempts (user principal))
  (match (map-get? user-ritual-profiles { user: user })
    user-data (get total-rituals-created user-data)
    u0
  )
)
