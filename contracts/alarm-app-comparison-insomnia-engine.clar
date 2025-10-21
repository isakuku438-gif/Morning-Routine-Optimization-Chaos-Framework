;; title: alarm-app-comparison-insomnia-engine
;; version: 1.0.0
;; summary: Tests 23 different wake-up apps while staying up until 3am researching optimal sleep cycles
;; description: Manages app comparison metrics and sleep deprivation tracking with reward mechanisms

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-INSUFFICIENT-FUNDS (err u402))
(define-constant MAX-APPS u23)
(define-constant RESEARCH-DEADLINE u180) ;; 3am in minutes from midnight
(define-constant BASE-REWARD u100)
(define-constant SLEEP-DEPRIVATION-MULTIPLIER u2)
(define-constant OPTIMIZATION-BONUS u50)

;; data variables
(define-data-var total-users uint u0)
(define-data-var total-research-sessions uint u0)
(define-data-var global-sleep-debt uint u0)
(define-data-var contract-balance uint u1000000) ;; Initial contract balance

;; data maps
(define-map user-profiles
  { user: principal }
  {
    apps-tested: uint,
    research-sessions: uint,
    total-sleep-debt: uint,
    last-session-time: uint,
    optimization-level: uint,
    rewards-earned: uint,
    is-active: bool
  }
)

(define-map app-ratings
  { app-id: uint, user: principal }
  {
    effectiveness-score: uint,
    sleep-disruption-level: uint,
    complexity-rating: uint,
    time-spent-researching: uint,
    would-recommend: bool
  }
)

(define-map research-sessions
  { session-id: uint, user: principal }
  {
    start-time: uint,
    end-time: uint,
    apps-compared: uint,
    sleep-hours-lost: uint,
    insights-generated: uint,
    procrastination-score: uint
  }
)

(define-map sleep-cycle-data
  { user: principal, date: uint }
  {
    intended-bedtime: uint,
    actual-bedtime: uint,
    wake-goal: uint,
    actual-wake-time: uint,
    sleep-quality: uint,
    research-time: uint
  }
)

;; public functions
(define-public (register-user)
  (let ((caller tx-sender))
    (asserts! (is-none (map-get? user-profiles { user: caller })) ERR-INVALID-INPUT)
    (map-set user-profiles
      { user: caller }
      {
        apps-tested: u0,
        research-sessions: u0,
        total-sleep-debt: u0,
        last-session-time: u0,
        optimization-level: u1,
        rewards-earned: u0,
        is-active: true
      }
    )
    (var-set total-users (+ (var-get total-users) u1))
    (ok "User registered successfully")
  )
)

(define-public (start-research-session (apps-to-test uint))
  (let (
    (caller tx-sender)
    (current-time stacks-block-height)
    (session-id (+ (var-get total-research-sessions) u1))
  )
    (asserts! (<= apps-to-test MAX-APPS) ERR-INVALID-INPUT)
    (asserts! (> apps-to-test u0) ERR-INVALID-INPUT)
    
    (map-set research-sessions
      { session-id: session-id, user: caller }
      {
        start-time: current-time,
        end-time: u0,
        apps-compared: apps-to-test,
        sleep-hours-lost: u0,
        insights-generated: u0,
        procrastination-score: u0
      }
    )
    
    (var-set total-research-sessions session-id)
    (ok session-id)
  )
)

(define-public (rate-app (app-id uint) (effectiveness uint) (sleep-disruption uint) (complexity uint) (research-time uint) (recommend bool))
  (let ((caller tx-sender))
    (asserts! (<= effectiveness u10) ERR-INVALID-INPUT)
    (asserts! (<= sleep-disruption u10) ERR-INVALID-INPUT)
    (asserts! (<= complexity u10) ERR-INVALID-INPUT)
    
    (map-set app-ratings
      { app-id: app-id, user: caller }
      {
        effectiveness-score: effectiveness,
        sleep-disruption-level: sleep-disruption,
        complexity-rating: complexity,
        time-spent-researching: research-time,
        would-recommend: recommend
      }
    )
    
    ;; Update user profile
    (match (map-get? user-profiles { user: caller })
      user-data (begin
        (map-set user-profiles
          { user: caller }
          (merge user-data { apps-tested: (+ (get apps-tested user-data) u1) })
        )
        true
      )
      false
    )
    
    (ok "App rated successfully")
  )
)

(define-public (end-research-session (session-id uint) (insights uint) (sleep-lost uint))
  (let (
    (caller tx-sender)
    (current-time stacks-block-height)
  )
    (match (map-get? research-sessions { session-id: session-id, user: caller })
      session-data
      (begin
        (asserts! (is-eq (get end-time session-data) u0) ERR-INVALID-INPUT)
        
        ;; Calculate procrastination score based on research time vs sleep lost
        (let ((procrastination (* sleep-lost SLEEP-DEPRIVATION-MULTIPLIER)))
          (map-set research-sessions
            { session-id: session-id, user: caller }
            (merge session-data {
              end-time: current-time,
              sleep-hours-lost: sleep-lost,
              insights-generated: insights,
              procrastination-score: procrastination
            })
          )
          
          ;; Update user profile
          (match (map-get? user-profiles { user: caller })
            user-data
            (begin
              (map-set user-profiles
                { user: caller }
                (merge user-data {
                  research-sessions: (+ (get research-sessions user-data) u1),
                  total-sleep-debt: (+ (get total-sleep-debt user-data) sleep-lost),
                  last-session-time: current-time
                })
              )
              
              ;; Update global stats
              (var-set global-sleep-debt (+ (var-get global-sleep-debt) sleep-lost))
              
              ;; Calculate and distribute rewards
              (unwrap! (calculate-and-distribute-rewards caller session-id insights procrastination) ERR-INSUFFICIENT-FUNDS)
              
              (ok "Research session completed successfully")
            )
            ERR-NOT-FOUND
          )
        )
      )
      ERR-NOT-FOUND
    )
  )
)

(define-public (log-sleep-data (date uint) (intended-bed uint) (actual-bed uint) (wake-goal uint) (actual-wake uint) (quality uint) (research-time uint))
  (let ((caller tx-sender))
    (asserts! (<= quality u10) ERR-INVALID-INPUT)
    
    (map-set sleep-cycle-data
      { user: caller, date: date }
      {
        intended-bedtime: intended-bed,
        actual-bedtime: actual-bed,
        wake-goal: wake-goal,
        actual-wake-time: actual-wake,
        sleep-quality: quality,
        research-time: research-time
      }
    )
    
    (ok "Sleep data logged successfully")
  )
)

;; read-only functions
(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

(define-read-only (get-app-rating (app-id uint) (user principal))
  (map-get? app-ratings { app-id: app-id, user: user })
)

(define-read-only (get-research-session (session-id uint) (user principal))
  (map-get? research-sessions { session-id: session-id, user: user })
)

(define-read-only (get-sleep-data (user principal) (date uint))
  (map-get? sleep-cycle-data { user: user, date: date })
)

(define-read-only (get-global-stats)
  {
    total-users: (var-get total-users),
    total-sessions: (var-get total-research-sessions),
    global-sleep-debt: (var-get global-sleep-debt),
    contract-balance: (var-get contract-balance)
  }
)

(define-read-only (calculate-optimization-score (user principal))
  (match (map-get? user-profiles { user: user })
    user-data
    (let (
      (apps-tested (get apps-tested user-data))
      (sessions (get research-sessions user-data))
      (sleep-debt (get total-sleep-debt user-data))
    )
      (if (> sessions u0)
        (/ (* apps-tested u100) (+ sessions sleep-debt))
        u0
      )
    )
    u0
  )
)

;; private functions
(define-private (calculate-and-distribute-rewards (user principal) (session-id uint) (insights uint) (procrastination uint))
  (let (
    (base-reward BASE-REWARD)
    (insight-bonus (* insights u10))
    (procrastination-penalty (/ procrastination u2))
    (total-reward (if (> (+ base-reward insight-bonus) procrastination-penalty)
                    (- (+ base-reward insight-bonus) procrastination-penalty)
                    u0))
  )
    (if (>= (var-get contract-balance) total-reward)
      (begin
        (var-set contract-balance (- (var-get contract-balance) total-reward))
        
        ;; Update user rewards
        (match (map-get? user-profiles { user: user })
          user-data
          (begin
            (map-set user-profiles
              { user: user }
              (merge user-data {
                rewards-earned: (+ (get rewards-earned user-data) total-reward)
              })
            )
            (ok total-reward)
          )
          ERR-NOT-FOUND
        )
      )
      ERR-INSUFFICIENT-FUNDS
    )
  )
)

(define-private (is-past-bedtime (current-time uint))
  (>= (mod current-time u1440) RESEARCH-DEADLINE)
)
