;;; ===================================================
;;; VERIFIABLE - AI CONTENT AUTHENTICATION SYSTEM
;;; ===================================================
;;; A decentralized system for verifying the authenticity of digital content
;;; to combat deepfakes and AI-generated misinformation that emerged during 
;;; the 2024 election cycle and beyond.
;;;
;;; This contract allows content creators, journalists, and organizations 
;;; to register authentic content with cryptographic proofs, while enabling
;;; the community to verify and report suspicious AI-generated content.
;;; ===================================================

;; ===================================================
;; CONSTANTS AND ERROR CODES
;; ===================================================

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-CONTENT (err u101))
(define-constant ERR-CONTENT-EXISTS (err u102))
(define-constant ERR-CONTENT-NOT-FOUND (err u103))
(define-constant ERR-INSUFFICIENT-STAKE (err u104))
(define-constant ERR-VOTING-ENDED (err u105))
(define-constant ERR-VOTING-ACTIVE (err u106))
(define-constant ERR-ALREADY-VOTED (err u107))
(define-constant ERR-INVALID-REPORTER (err u108))
(define-constant ERR-REPORTER-EXISTS (err u109))
(define-constant ERR-INVALID-VERIFICATION-TYPE (err u110))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u111))
(define-constant ERR-CLAIM-TOO-EARLY (err u112))

;; Verification types
(define-constant VERIFICATION-AUTHENTIC u1)
(define-constant VERIFICATION-SUSPICIOUS u2)
(define-constant VERIFICATION-DEEPFAKE u3)

;; Minimum stake requirements (in microSTX)
(define-constant MIN-CONTENT-STAKE u1000000) ;; 1 STX
(define-constant MIN-REPORTER-STAKE u500000) ;; 0.5 STX
(define-constant VOTING-DURATION u144) ;; ~24 hours in blocks

;; Reputation thresholds
(define-constant MIN-REPORTER-REPUTATION u10)
(define-constant REPUTATION-REWARD u5)
(define-constant REPUTATION-PENALTY u10)

;; ===================================================
;; DATA STRUCTURES
;; ===================================================

;; Content registry - stores verified authentic content
(define-map content-registry
    { content-hash: (buff 32) }
    {
        creator: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        content-type: (string-ascii 20),
        timestamp: uint,
        block-height: uint,
        stake-amount: uint,
        verification-count: uint,
        authenticity-score: uint,
        is-verified: bool
    }
)

;; Suspicious content reports
(define-map suspicious-reports
    { report-id: uint }
    {
        content-hash: (buff 32),
        reporter: principal,
        reported-at: uint,
        report-type: uint,
        evidence-hash: (buff 32),
        stake-amount: uint,
        voting-ends-at: uint,
        votes-authentic: uint,
        votes-fake: uint,
        is-resolved: bool,
        resolution: (optional uint)
    }
)

;; Verified reporters registry
(define-map verified-reporters
    { reporter: principal }
    {
        registration-height: uint,
        reputation-score: uint,
        reports-submitted: uint,
        successful-reports: uint,
        stake-amount: uint,
        is-active: bool
    }
)

;; Voting records to prevent double voting
(define-map report-votes
    { report-id: uint, voter: principal }
    {
        vote: uint, ;; 1 for authentic, 2 for fake
        voted-at: uint
    }
)

;; User reputation tracking
(define-map user-reputation
    { user: principal }
    {
        total-score: uint,
        content-created: uint,
        votes-cast: uint,
        accurate-votes: uint
    }
)

;; ===================================================
;; DATA VARIABLES
;; ===================================================

(define-data-var next-report-id uint u1)
(define-data-var total-content-registered uint u0)
(define-data-var total-reports-filed uint u0)
(define-data-var contract-balance uint u0)

;; ===================================================
;; PRIVATE FUNCTIONS
;; ===================================================

;; Calculate authenticity score based on verification count and community feedback
(define-private (calculate-authenticity-score (verifications uint) (votes-authentic uint) (votes-fake uint))
    (let (
        (total-votes (+ votes-authentic votes-fake))
        (authenticity-ratio (if (> total-votes u0) 
                              (/ (* votes-authentic u100) total-votes) 
                              u50))
        (verification-bonus (* verifications u10))
    )
    (+ authenticity-ratio verification-bonus)
    )
)

;; Update user reputation based on voting accuracy
(define-private (update-user-reputation (user principal) (reputation-change int))
    (let (
        (current-rep (default-to { total-score: u50, content-created: u0, votes-cast: u0, accurate-votes: u0 }
                                 (map-get? user-reputation { user: user })))
        (new-score (if (< reputation-change 0)
                      (if (>= (get total-score current-rep) (to-uint (* reputation-change -1)))
                          (- (get total-score current-rep) (to-uint (* reputation-change -1)))
                          u0)
                      (+ (get total-score current-rep) (to-uint reputation-change))))
    )
    (map-set user-reputation
        { user: user }
        (merge current-rep { total-score: new-score })
    )
    )
)

;; Validate content hash format
(define-private (is-valid-content-hash (hash (buff 32)))
    (> (len hash) u0)
)

;; Check if user has minimum reputation for reporting
(define-private (has-sufficient-reputation (user principal))
    (let (
        (user-rep (default-to { total-score: u0, content-created: u0, votes-cast: u0, accurate-votes: u0 }
                               (map-get? user-reputation { user: user })))
    )
    (>= (get total-score user-rep) MIN-REPORTER-REPUTATION)
    )
)

;; ===================================================
;; PUBLIC FUNCTIONS - CONTENT REGISTRATION
;; ===================================================

;; Register authentic content with cryptographic proof
(define-public (register-content 
    (content-hash (buff 32))
    (title (string-ascii 100))
    (description (string-ascii 500))
    (content-type (string-ascii 20))
    (stake-amount uint))
    
    (let (
        (current-height stacks-block-height)
        (current-time stx-liquid-supply)
    )
    (asserts! (is-valid-content-hash content-hash) ERR-INVALID-CONTENT)
    (asserts! (>= stake-amount MIN-CONTENT-STAKE) ERR-INSUFFICIENT-STAKE)
    (asserts! (is-none (map-get? content-registry { content-hash: content-hash })) ERR-CONTENT-EXISTS)
    
    ;; Transfer stake to contract
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    ;; Register content
    (map-set content-registry
        { content-hash: content-hash }
        {
            creator: tx-sender,
            title: title,
            description: description,
            content-type: content-type,
            timestamp: current-time,
            block-height: current-height,
            stake-amount: stake-amount,
            verification-count: u1,
            authenticity-score: u100,
            is-verified: true
        }
    )
    
    ;; Update statistics
    (var-set total-content-registered (+ (var-get total-content-registered) u1))
    (var-set contract-balance (+ (var-get contract-balance) stake-amount))
    
    ;; Update creator reputation
    (update-user-reputation tx-sender 10)
    
    (ok content-hash)
    )
)

;; Verify existing content (community verification)
(define-public (verify-content (content-hash (buff 32)))
    (let (
        (content-data (unwrap! (map-get? content-registry { content-hash: content-hash }) ERR-CONTENT-NOT-FOUND))
        (new-verification-count (+ (get verification-count content-data) u1))
        (new-authenticity-score (calculate-authenticity-score new-verification-count u0 u0))
    )
    
    ;; Update content verification
    (map-set content-registry
        { content-hash: content-hash }
        (merge content-data {
            verification-count: new-verification-count,
            authenticity-score: new-authenticity-score
        })
    )
    
    ;; Reward verifier with reputation
    (update-user-reputation tx-sender 2)
    
    (ok new-verification-count)
    )
)

;; ===================================================
;; PUBLIC FUNCTIONS - REPORTER MANAGEMENT
;; ===================================================

;; Register as a verified reporter
(define-public (register-reporter (stake-amount uint))
    (let (
        (current-height stacks-block-height)
    )
    (asserts! (>= stake-amount MIN-REPORTER-STAKE) ERR-INSUFFICIENT-STAKE)
    (asserts! (is-none (map-get? verified-reporters { reporter: tx-sender })) ERR-REPORTER-EXISTS)
    (asserts! (has-sufficient-reputation tx-sender) ERR-INSUFFICIENT-REPUTATION)
    
    ;; Transfer stake to contract
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    ;; Register reporter
    (map-set verified-reporters
        { reporter: tx-sender }
        {
            registration-height: current-height,
            reputation-score: u50,
            reports-submitted: u0,
            successful-reports: u0,
            stake-amount: stake-amount,
            is-active: true
        }
    )
    
    (var-set contract-balance (+ (var-get contract-balance) stake-amount))
    (ok true)
    )
)

;; ===================================================
;; PUBLIC FUNCTIONS - REPORTING SYSTEM
;; ===================================================

;; Report suspicious or fake content
(define-public (report-suspicious-content
    (content-hash (buff 32))
    (report-type uint)
    (evidence-hash (buff 32))
    (stake-amount uint))
    
    (let (
        (report-id (var-get next-report-id))
        (current-height stacks-block-height)
        (voting-end-height (+ current-height VOTING-DURATION))
        (reporter-data (unwrap! (map-get? verified-reporters { reporter: tx-sender }) ERR-INVALID-REPORTER))
    )
    
    (asserts! (get is-active reporter-data) ERR-INVALID-REPORTER)
    (asserts! (>= stake-amount MIN-REPORTER-STAKE) ERR-INSUFFICIENT-STAKE)
    (asserts! (is-valid-content-hash content-hash) ERR-INVALID-CONTENT)
    (asserts! (is-valid-content-hash evidence-hash) ERR-INVALID-CONTENT)
    (asserts! (or (is-eq report-type VERIFICATION-SUSPICIOUS)
                  (or (is-eq report-type VERIFICATION-DEEPFAKE)
                      (is-eq report-type VERIFICATION-AUTHENTIC))) ERR-INVALID-VERIFICATION-TYPE)
    
    ;; Transfer stake to contract
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    ;; Create report
    (map-set suspicious-reports
        { report-id: report-id }
        {
            content-hash: content-hash,
            reporter: tx-sender,
            reported-at: current-height,
            report-type: report-type,
            evidence-hash: evidence-hash,
            stake-amount: stake-amount,
            voting-ends-at: voting-end-height,
            votes-authentic: u0,
            votes-fake: u0,
            is-resolved: false,
            resolution: none
        }
    )
    
    ;; Update reporter stats
    (map-set verified-reporters
        { reporter: tx-sender }
        (merge reporter-data {
            reports-submitted: (+ (get reports-submitted reporter-data) u1)
        })
    )
    
    ;; Update global stats
    (var-set next-report-id (+ report-id u1))
    (var-set total-reports-filed (+ (var-get total-reports-filed) u1))
    (var-set contract-balance (+ (var-get contract-balance) stake-amount))
    
    (ok report-id)
    )
)

;; Vote on suspicious content report
(define-public (vote-on-report (report-id uint) (vote uint))
    (let (
        (report-data (unwrap! (map-get? suspicious-reports { report-id: report-id }) ERR-CONTENT-NOT-FOUND))
        (current-height stacks-block-height)
        (voter-rep (default-to { total-score: u0, content-created: u0, votes-cast: u0, accurate-votes: u0 }
                                (map-get? user-reputation { user: tx-sender })))
    )
    
    (asserts! (< current-height (get voting-ends-at report-data)) ERR-VOTING-ENDED)
    (asserts! (not (get is-resolved report-data)) ERR-VOTING-ENDED)
    (asserts! (or (is-eq vote u1) (is-eq vote u2)) ERR-INVALID-VERIFICATION-TYPE)
    (asserts! (is-none (map-get? report-votes { report-id: report-id, voter: tx-sender })) ERR-ALREADY-VOTED)
    (asserts! (>= (get total-score voter-rep) MIN-REPORTER-REPUTATION) ERR-INSUFFICIENT-REPUTATION)
    
    ;; Record vote
    (map-set report-votes
        { report-id: report-id, voter: tx-sender }
        {
            vote: vote,
            voted-at: current-height
        }
    )
    
    ;; Update vote counts
    (let (
        (new-votes-authentic (if (is-eq vote u1) 
                               (+ (get votes-authentic report-data) u1)
                               (get votes-authentic report-data)))
        (new-votes-fake (if (is-eq vote u2)
                          (+ (get votes-fake report-data) u1)
                          (get votes-fake report-data)))
    )
    
    (map-set suspicious-reports
        { report-id: report-id }
        (merge report-data {
            votes-authentic: new-votes-authentic,
            votes-fake: new-votes-fake
        })
    )
    )
    
    ;; Update voter reputation
    (map-set user-reputation
        { user: tx-sender }
        (merge voter-rep {
            votes-cast: (+ (get votes-cast voter-rep) u1)
        })
    )
    
    (ok true)
    )
)

;; Resolve report after voting period
(define-public (resolve-report (report-id uint))
    (let (
        (report-data (unwrap! (map-get? suspicious-reports { report-id: report-id }) ERR-CONTENT-NOT-FOUND))
        (current-height stacks-block-height)
        (votes-authentic (get votes-authentic report-data))
        (votes-fake (get votes-fake report-data))
        (total-votes (+ votes-authentic votes-fake))
        (reporter (get reporter report-data))
        (reporter-data (unwrap! (map-get? verified-reporters { reporter: reporter }) ERR-INVALID-REPORTER))
    )
    
    (asserts! (>= current-height (get voting-ends-at report-data)) ERR-VOTING-ACTIVE)
    (asserts! (not (get is-resolved report-data)) ERR-VOTING-ENDED)
    
    (let (
        (resolution (if (> votes-fake votes-authentic) 
                      (some VERIFICATION-DEEPFAKE)
                      (some VERIFICATION-AUTHENTIC)))
        (reporter-successful (is-eq (unwrap-panic resolution) VERIFICATION-DEEPFAKE))
    )
    
    ;; Update report resolution
    (map-set suspicious-reports
        { report-id: report-id }
        (merge report-data {
            is-resolved: true,
            resolution: resolution
        })
    )
    
    ;; Update reporter stats and reputation
    (if reporter-successful
        (begin
            (map-set verified-reporters
                { reporter: reporter }
                (merge reporter-data {
                    successful-reports: (+ (get successful-reports reporter-data) u1),
                    reputation-score: (+ (get reputation-score reporter-data) REPUTATION-REWARD)
                })
            )
            (update-user-reputation reporter (to-int REPUTATION-REWARD))
        )
        (begin
            (update-user-reputation reporter (- (to-int REPUTATION-PENALTY)))
        )
    )
    
    (ok resolution)
    )
    )
)

;; ===================================================
;; PUBLIC FUNCTIONS - REWARDS AND CLAIMS
;; ===================================================

;; Claim rewards for successful reporting
(define-public (claim-reporter-reward (report-id uint))
    (let (
        (report-data (unwrap! (map-get? suspicious-reports { report-id: report-id }) ERR-CONTENT-NOT-FOUND))
        (current-height stacks-block-height)
        (reporter (get reporter report-data))
    )
    
    (asserts! (is-eq tx-sender reporter) ERR-NOT-AUTHORIZED)
    (asserts! (get is-resolved report-data) ERR-VOTING-ACTIVE)
    (asserts! (>= current-height (+ (get voting-ends-at report-data) u144)) ERR-CLAIM-TOO-EARLY)
    
    (match (get resolution report-data)
        resolution-value
            (if (is-eq resolution-value VERIFICATION-DEEPFAKE)
                (let (
                    (reward-amount (* (get stake-amount report-data) u2))
                )
                (try! (as-contract (stx-transfer? reward-amount tx-sender reporter)))
                (var-set contract-balance (- (var-get contract-balance) reward-amount))
                (ok reward-amount)
                )
                (ok u0)
            )
        (ok u0)
    )
    )
)

;; ===================================================
;; READ-ONLY FUNCTIONS
;; ===================================================

;; Get content information
(define-read-only (get-content-info (content-hash (buff 32)))
    (map-get? content-registry { content-hash: content-hash })
)

;; Get report information
(define-read-only (get-report-info (report-id uint))
    (map-get? suspicious-reports { report-id: report-id })
)

;; Get reporter information
(define-read-only (get-reporter-info (reporter principal))
    (map-get? verified-reporters { reporter: reporter })
)

;; Get user reputation
(define-read-only (get-user-reputation (user principal))
    (map-get? user-reputation { user: user })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-content: (var-get total-content-registered),
        total-reports: (var-get total-reports-filed),
        next-report-id: (var-get next-report-id),
        contract-balance: (var-get contract-balance)
    }
)

;; Check if content is verified authentic
(define-read-only (is-content-verified (content-hash (buff 32)))
    (match (map-get? content-registry { content-hash: content-hash })
        content-data (get is-verified content-data)
        false
    )
)

;; Get authenticity score for content
(define-read-only (get-authenticity-score (content-hash (buff 32)))
    (match (map-get? content-registry { content-hash: content-hash })
        content-data (some (get authenticity-score content-data))
        none
    )
)

;; Check voting status of a report
(define-read-only (get-voting-status (report-id uint))
    (match (map-get? suspicious-reports { report-id: report-id })
        report-data 
            (some {
                votes-authentic: (get votes-authentic report-data),
                votes-fake: (get votes-fake report-data),
                voting-ends-at: (get voting-ends-at report-data),
                is-resolved: (get is-resolved report-data),
                resolution: (get resolution report-data)
            })
        none
    )
)

;; ===================================================
;; ADMIN FUNCTIONS (Contract Owner Only)
;; ===================================================

;; Emergency pause function for critical issues
(define-public (emergency-withdraw (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (try! (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER)))
        (var-set contract-balance (- (var-get contract-balance) amount))
        (ok amount)
    )
)