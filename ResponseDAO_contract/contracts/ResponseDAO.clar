;; title: ResponseDAO
;; version: 1.0.0
;; summary: Emergency response voting contract for time-critical decision-making
;; description: Features accelerated voting windows and oracle-verified crisis authorization

;; ============================================
;; TRAITS
;; ============================================

;; ============================================
;; CONSTANTS
;; ============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-PROPOSAL-EXPIRED (err u102))
(define-constant ERR-PROPOSAL-NOT-ACTIVE (err u103))
(define-constant ERR-ALREADY-VOTED (err u104))
(define-constant ERR-CRISIS-NOT-ACTIVE (err u105))
(define-constant ERR-INVALID-VOTING-WINDOW (err u106))
(define-constant ERR-PROPOSAL-NOT-ENDED (err u107))
(define-constant ERR-ALREADY-EXECUTED (err u108))
(define-constant ERR-QUORUM-NOT-MET (err u109))
(define-constant ERR-INVALID-CRISIS-LEVEL (err u110))
(define-constant ERR-ORACLE-NOT-AUTHORIZED (err u111))
(define-constant ERR-MEMBER-EXISTS (err u112))
(define-constant ERR-NOT-MEMBER (err u113))
(define-constant ERR-ZERO-VOTING-POWER (err u114))

;; Voting windows (in blocks) - approximately 10 min/block on Stacks
(define-constant STANDARD-VOTING-WINDOW u144)     ;; ~24 hours (standard)
(define-constant ACCELERATED-VOTING-WINDOW u36)   ;; ~6 hours (crisis level 1)
(define-constant EMERGENCY-VOTING-WINDOW u12)     ;; ~2 hours (crisis level 2)
(define-constant CRITICAL-VOTING-WINDOW u6)       ;; ~1 hour (crisis level 3)

;; Quorum thresholds (percentage of total voting power)
(define-constant STANDARD-QUORUM u50)             ;; 50% for standard proposals
(define-constant CRISIS-QUORUM u30)               ;; 30% for crisis proposals

;; Proposal statuses
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-PASSED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-EXECUTED u4)
(define-constant STATUS-EXPIRED u5)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Contract owner (can add oracles and initial setup)
(define-data-var contract-owner principal tx-sender)

;; Proposal counter
(define-data-var proposal-counter uint u0)

;; Total voting power in the DAO
(define-data-var total-voting-power uint u0)

;; Crisis state
(define-data-var crisis-active bool false)
(define-data-var crisis-level uint u0)  ;; 0 = none, 1 = accelerated, 2 = emergency, 3 = critical
(define-data-var crisis-expiry uint u0)

;; ============================================
;; DATA MAPS
;; ============================================

;; Member registry with voting power
(define-map members
    principal
    { voting-power: uint, joined-at: uint })

;; Authorized oracles for crisis verification
(define-map authorized-oracles principal bool)

;; Proposals storage
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        created-at: uint,
        ends-at: uint,
        votes-for: uint,
        votes-against: uint,
        status: uint,
        is-crisis-proposal: bool,
        execution-data: (optional (buff 256))
    })

;; Vote tracking
(define-map votes
    { proposal-id: uint, voter: principal }
    { vote: bool, power: uint })

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender (var-get contract-owner)))

;; Check if caller is authorized oracle
(define-private (is-authorized-oracle (caller principal))
    (default-to false (map-get? authorized-oracles caller)))

;; Check if caller is a member
(define-private (is-member (who principal))
    (is-some (map-get? members who)))

;; Get voting window based on crisis level
(define-private (get-voting-window)
    (let ((level (var-get crisis-level)))
        (if (var-get crisis-active)
            (if (is-eq level u3)
                CRITICAL-VOTING-WINDOW
                (if (is-eq level u2)
                    EMERGENCY-VOTING-WINDOW
                    (if (is-eq level u1)
                        ACCELERATED-VOTING-WINDOW
                        STANDARD-VOTING-WINDOW)))
            STANDARD-VOTING-WINDOW)))

;; Get required quorum based on proposal type
(define-private (get-required-quorum (is-crisis bool))
    (if is-crisis
        CRISIS-QUORUM
        STANDARD-QUORUM))

;; Calculate if quorum is met
(define-private (quorum-met (votes-for uint) (votes-against uint) (required-percentage uint))
    (let (
        (total-votes (+ votes-for votes-against))
        (total-power (var-get total-voting-power))
    )
        (if (is-eq total-power u0)
            false
            (>= (* total-votes u100) (* total-power required-percentage)))))

;; ============================================
;; PUBLIC FUNCTIONS - ADMIN
;; ============================================

;; Transfer ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)))

;; Add authorized oracle
(define-public (add-oracle (oracle principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-set authorized-oracles oracle true)
        (ok true)))

;; Remove authorized oracle
(define-public (remove-oracle (oracle principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-delete authorized-oracles oracle)
        (ok true)))

;; Add member with voting power
(define-public (add-member (member principal) (voting-power uint))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-member member)) ERR-MEMBER-EXISTS)
        (asserts! (> voting-power u0) ERR-ZERO-VOTING-POWER)
        (map-set members member { voting-power: voting-power, joined-at: stacks-block-height })
        (var-set total-voting-power (+ (var-get total-voting-power) voting-power))
        (ok true)))

;; Remove member
(define-public (remove-member (member principal))
    (let ((member-data (unwrap! (map-get? members member) ERR-NOT-MEMBER)))
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set total-voting-power (- (var-get total-voting-power) (get voting-power member-data)))
        (map-delete members member)
        (ok true)))

;; Update member voting power
(define-public (update-voting-power (member principal) (new-power uint))
    (let ((member-data (unwrap! (map-get? members member) ERR-NOT-MEMBER)))
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> new-power u0) ERR-ZERO-VOTING-POWER)
        (var-set total-voting-power
            (+ (- (var-get total-voting-power) (get voting-power member-data)) new-power))
        (map-set members member
            { voting-power: new-power, joined-at: (get joined-at member-data) })
        (ok true)))

;; ============================================
;; PUBLIC FUNCTIONS - ORACLE CRISIS MANAGEMENT
;; ============================================

;; Activate crisis mode (oracle only)
(define-public (activate-crisis (level uint) (duration uint))
    (begin
        (asserts! (is-authorized-oracle tx-sender) ERR-ORACLE-NOT-AUTHORIZED)
        (asserts! (and (>= level u1) (<= level u3)) ERR-INVALID-CRISIS-LEVEL)
        (var-set crisis-active true)
        (var-set crisis-level level)
        (var-set crisis-expiry (+ stacks-block-height duration))
        (print { event: "crisis-activated", level: level, expires-at: (+ stacks-block-height duration), oracle: tx-sender })
        (ok true)))

;; Deactivate crisis mode (oracle only)
(define-public (deactivate-crisis)
    (begin
        (asserts! (is-authorized-oracle tx-sender) ERR-ORACLE-NOT-AUTHORIZED)
        (var-set crisis-active false)
        (var-set crisis-level u0)
        (var-set crisis-expiry u0)
        (print { event: "crisis-deactivated", oracle: tx-sender })
        (ok true)))

;; Escalate crisis level (oracle only)
(define-public (escalate-crisis)
    (let ((current-level (var-get crisis-level)))
        (asserts! (is-authorized-oracle tx-sender) ERR-ORACLE-NOT-AUTHORIZED)
        (asserts! (var-get crisis-active) ERR-CRISIS-NOT-ACTIVE)
        (asserts! (< current-level u3) ERR-INVALID-CRISIS-LEVEL)
        (var-set crisis-level (+ current-level u1))
        (print { event: "crisis-escalated", new-level: (+ current-level u1), oracle: tx-sender })
        (ok true)))

;; ============================================
;; PUBLIC FUNCTIONS - PROPOSALS
;; ============================================

;; Create a standard proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-utf8 500))
    (execution-data (optional (buff 256))))
    (let (
        (proposal-id (+ (var-get proposal-counter) u1))
        (voting-window (get-voting-window))
        (is-crisis (var-get crisis-active))
    )
        (asserts! (is-member tx-sender) ERR-NOT-AUTHORIZED)
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            created-at: stacks-block-height,
            ends-at: (+ stacks-block-height voting-window),
            votes-for: u0,
            votes-against: u0,
            status: STATUS-ACTIVE,
            is-crisis-proposal: is-crisis,
            execution-data: execution-data
        })
        (var-set proposal-counter proposal-id)
        (print {
            event: "proposal-created",
            proposal-id: proposal-id,
            proposer: tx-sender,
            voting-window: voting-window,
            is-crisis: is-crisis
        })
        (ok proposal-id)))

;; Create emergency proposal (crisis mode only, reduced window)
(define-public (create-emergency-proposal
    (title (string-ascii 100))
    (description (string-utf8 500))
    (execution-data (optional (buff 256))))
    (let (
        (proposal-id (+ (var-get proposal-counter) u1))
        (voting-window (get-voting-window))
    )
        (asserts! (is-member tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (var-get crisis-active) ERR-CRISIS-NOT-ACTIVE)
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            created-at: stacks-block-height,
            ends-at: (+ stacks-block-height voting-window),
            votes-for: u0,
            votes-against: u0,
            status: STATUS-ACTIVE,
            is-crisis-proposal: true,
            execution-data: execution-data
        })
        (var-set proposal-counter proposal-id)
        (print {
            event: "emergency-proposal-created",
            proposal-id: proposal-id,
            proposer: tx-sender,
            voting-window: voting-window,
            crisis-level: (var-get crisis-level)
        })
        (ok proposal-id)))

;; Vote on a proposal
(define-public (vote (proposal-id uint) (vote-for bool))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-MEMBER))
        (voting-power (get voting-power member-data))
    )
        ;; Check proposal is active
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)
        ;; Check voting period hasn't ended
        (asserts! (<= stacks-block-height (get ends-at proposal)) ERR-PROPOSAL-EXPIRED)
        ;; Check hasn't already voted
        (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) ERR-ALREADY-VOTED)

        ;; Record vote
        (map-set votes
            { proposal-id: proposal-id, voter: tx-sender }
            { vote: vote-for, power: voting-power })

        ;; Update proposal vote counts
        (map-set proposals proposal-id
            (merge proposal {
                votes-for: (if vote-for
                    (+ (get votes-for proposal) voting-power)
                    (get votes-for proposal)),
                votes-against: (if vote-for
                    (get votes-against proposal)
                    (+ (get votes-against proposal) voting-power))
            }))

        (print {
            event: "vote-cast",
            proposal-id: proposal-id,
            voter: tx-sender,
            vote-for: vote-for,
            power: voting-power
        })
        (ok true)))

;; Finalize a proposal after voting period ends
(define-public (finalize-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (required-quorum (get-required-quorum (get is-crisis-proposal proposal)))
    )
        ;; Check proposal is still active
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)
        ;; Check voting period has ended
        (asserts! (> stacks-block-height (get ends-at proposal)) ERR-PROPOSAL-NOT-ENDED)

        ;; Check quorum and determine outcome
        (if (quorum-met (get votes-for proposal) (get votes-against proposal) required-quorum)
            (if (> (get votes-for proposal) (get votes-against proposal))
                ;; Proposal passed
                (begin
                    (map-set proposals proposal-id (merge proposal { status: STATUS-PASSED }))
                    (print { event: "proposal-passed", proposal-id: proposal-id })
                    (ok STATUS-PASSED))
                ;; Proposal rejected
                (begin
                    (map-set proposals proposal-id (merge proposal { status: STATUS-REJECTED }))
                    (print { event: "proposal-rejected", proposal-id: proposal-id })
                    (ok STATUS-REJECTED)))
            ;; Quorum not met - expired
            (begin
                (map-set proposals proposal-id (merge proposal { status: STATUS-EXPIRED }))
                (print { event: "proposal-expired", proposal-id: proposal-id, reason: "quorum-not-met" })
                (ok STATUS-EXPIRED)))))

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
    (let ((proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND)))
        ;; Check proposal passed
        (asserts! (is-eq (get status proposal) STATUS-PASSED) ERR-PROPOSAL-NOT-ACTIVE)
        ;; Mark as executed
        (map-set proposals proposal-id (merge proposal { status: STATUS-EXECUTED }))
        (print {
            event: "proposal-executed",
            proposal-id: proposal-id,
            execution-data: (get execution-data proposal)
        })
        (ok true)))

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id))

;; Get member info
(define-read-only (get-member (who principal))
    (map-get? members who))

;; Get vote record
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter }))

;; Get current crisis state
(define-read-only (get-crisis-state)
    {
        active: (var-get crisis-active),
        level: (var-get crisis-level),
        expiry: (var-get crisis-expiry),
        current-block: stacks-block-height
    })

;; Get current voting window
(define-read-only (get-current-voting-window)
    (get-voting-window))

;; Get total voting power
(define-read-only (get-total-voting-power)
    (var-get total-voting-power))

;; Get proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-counter))

;; Check if address is oracle
(define-read-only (is-oracle (who principal))
    (is-authorized-oracle who))

;; Check if address is member
(define-read-only (check-membership (who principal))
    (is-member who))

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner))

;; Calculate proposal result without finalizing
(define-read-only (get-proposal-result (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let (
            (required-quorum (get-required-quorum (get is-crisis-proposal proposal)))
            (has-quorum (quorum-met (get votes-for proposal) (get votes-against proposal) required-quorum))
            (voting-ended (> stacks-block-height (get ends-at proposal)))
        )
            (ok {
                votes-for: (get votes-for proposal),
                votes-against: (get votes-against proposal),
                quorum-met: has-quorum,
                voting-ended: voting-ended,
                current-status: (get status proposal),
                would-pass: (and has-quorum (> (get votes-for proposal) (get votes-against proposal)))
            }))
        ERR-PROPOSAL-NOT-FOUND))
