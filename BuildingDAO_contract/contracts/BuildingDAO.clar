;; title: BuildingDAO
;; version: 1.0.0
;; summary: Apartment governance protocol for resident participation
;; description: Token-weighted voting and shared treasury fund allocation for building management decisions

;; traits
;;

;; token definitions
(define-fungible-token governance-token)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NOT-RESIDENT (err u101))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u102))
(define-constant ERR-PROPOSAL-EXPIRED (err u103))
(define-constant ERR-PROPOSAL-NOT-ACTIVE (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-INSUFFICIENT-TOKENS (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-INSUFFICIENT-TREASURY (err u108))
(define-constant ERR-PROPOSAL-NOT-PASSED (err u109))
(define-constant ERR-ALREADY-EXECUTED (err u110))
(define-constant ERR-VOTING-NOT-ENDED (err u111))
(define-constant ERR-ALREADY-RESIDENT (err u112))

;; Proposal status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-PASSED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-EXECUTED u4)

;; Voting duration in blocks (approximately 7 days at ~10 min/block)
(define-constant VOTING-DURATION u1008)

;; Minimum quorum percentage (30%)
(define-constant QUORUM-PERCENTAGE u30)

;; data vars
(define-data-var proposal-count uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var total-residents uint u0)

;; data maps

;; Resident information
(define-map residents
    principal
    {
        unit-number: (string-ascii 10),
        token-balance: uint,
        is-active: bool,
        registered-at: uint
    }
)

;; Proposal information
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        amount-requested: uint,
        recipient: principal,
        votes-for: uint,
        votes-against: uint,
        status: uint,
        start-block: uint,
        end-block: uint,
        executed: bool
    }
)

;; Track who has voted on which proposal
(define-map votes
    { proposal-id: uint, voter: principal }
    { amount: uint, vote-for: bool }
)

;; public functions

;; Register a new resident (only contract owner can add residents)
(define-public (register-resident (resident principal) (unit-number (string-ascii 10)) (initial-tokens uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? residents resident)) ERR-ALREADY-RESIDENT)
        (asserts! (> initial-tokens u0) ERR-INVALID-AMOUNT)

        ;; Mint governance tokens
        (try! (ft-mint? governance-token initial-tokens resident))

        ;; Register resident
        (map-set residents resident {
            unit-number: unit-number,
            token-balance: initial-tokens,
            is-active: true,
            registered-at: stacks-block-height
        })

        (var-set total-residents (+ (var-get total-residents) u1))
        (ok true)
    )
)

;; Deactivate a resident (only contract owner)
(define-public (deactivate-resident (resident principal))
    (let ((resident-data (unwrap! (map-get? residents resident) ERR-NOT-RESIDENT)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

        (map-set residents resident (merge resident-data { is-active: false }))
        (var-set total-residents (- (var-get total-residents) u1))
        (ok true)
    )
)

;; Contribute to treasury
(define-public (contribute-to-treasury (amount uint))
    (begin
        (asserts! (is-some (map-get? residents tx-sender)) ERR-NOT-RESIDENT)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (ok true)
    )
)

;; Create a new proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-utf8 500))
    (amount-requested uint)
    (recipient principal))
    (let
        (
            (resident-data (unwrap! (map-get? residents tx-sender) ERR-NOT-RESIDENT))
            (proposal-id (+ (var-get proposal-count) u1))
        )
        (asserts! (get is-active resident-data) ERR-NOT-RESIDENT)
        (asserts! (<= amount-requested (var-get treasury-balance)) ERR-INSUFFICIENT-TREASURY)

        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            amount-requested: amount-requested,
            recipient: recipient,
            votes-for: u0,
            votes-against: u0,
            status: STATUS-ACTIVE,
            start-block: stacks-block-height,
            end-block: (+ stacks-block-height VOTING-DURATION),
            executed: false
        })

        (var-set proposal-count proposal-id)
        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (vote-for bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (resident-data (unwrap! (map-get? residents tx-sender) ERR-NOT-RESIDENT))
            (voter-balance (ft-get-balance governance-token tx-sender))
        )
        ;; Check resident is active
        (asserts! (get is-active resident-data) ERR-NOT-RESIDENT)

        ;; Check proposal is active
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)

        ;; Check voting period hasn't ended
        (asserts! (<= stacks-block-height (get end-block proposal)) ERR-PROPOSAL-EXPIRED)

        ;; Check hasn't already voted
        (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) ERR-ALREADY-VOTED)

        ;; Check has tokens to vote with
        (asserts! (> voter-balance u0) ERR-INSUFFICIENT-TOKENS)

        ;; Record vote
        (map-set votes
            { proposal-id: proposal-id, voter: tx-sender }
            { amount: voter-balance, vote-for: vote-for }
        )

        ;; Update proposal vote counts
        (if vote-for
            (map-set proposals proposal-id
                (merge proposal { votes-for: (+ (get votes-for proposal) voter-balance) }))
            (map-set proposals proposal-id
                (merge proposal { votes-against: (+ (get votes-against proposal) voter-balance) }))
        )

        (ok true)
    )
)

;; Finalize a proposal after voting period ends
(define-public (finalize-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
            (total-supply (ft-get-supply governance-token))
            (quorum-threshold (/ (* total-supply QUORUM-PERCENTAGE) u100))
        )
        ;; Check proposal is still active
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)

        ;; Check voting period has ended
        (asserts! (> stacks-block-height (get end-block proposal)) ERR-VOTING-NOT-ENDED)

        ;; Determine if proposal passed (quorum met and majority votes for)
        (if (and
                (>= total-votes quorum-threshold)
                (> (get votes-for proposal) (get votes-against proposal)))
            (map-set proposals proposal-id (merge proposal { status: STATUS-PASSED }))
            (map-set proposals proposal-id (merge proposal { status: STATUS-REJECTED }))
        )

        (ok true)
    )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
    (let ((proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND)))
        ;; Check proposal passed
        (asserts! (is-eq (get status proposal) STATUS-PASSED) ERR-PROPOSAL-NOT-PASSED)

        ;; Check not already executed
        (asserts! (not (get executed proposal)) ERR-ALREADY-EXECUTED)

        ;; Check treasury has enough funds
        (asserts! (<= (get amount-requested proposal) (var-get treasury-balance)) ERR-INSUFFICIENT-TREASURY)

        ;; Transfer funds to recipient
        (try! (as-contract (stx-transfer? (get amount-requested proposal) tx-sender (get recipient proposal))))

        ;; Update treasury balance
        (var-set treasury-balance (- (var-get treasury-balance) (get amount-requested proposal)))

        ;; Mark as executed
        (map-set proposals proposal-id (merge proposal { status: STATUS-EXECUTED, executed: true }))

        (ok true)
    )
)

;; Transfer governance tokens between residents
(define-public (transfer-tokens (amount uint) (recipient principal))
    (let
        (
            (sender-data (unwrap! (map-get? residents tx-sender) ERR-NOT-RESIDENT))
            (recipient-data (unwrap! (map-get? residents recipient) ERR-NOT-RESIDENT))
        )
        (asserts! (get is-active sender-data) ERR-NOT-RESIDENT)
        (asserts! (get is-active recipient-data) ERR-NOT-RESIDENT)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        (try! (ft-transfer? governance-token amount tx-sender recipient))

        ;; Update token balances in resident records
        (map-set residents tx-sender
            (merge sender-data { token-balance: (- (get token-balance sender-data) amount) }))
        (map-set residents recipient
            (merge recipient-data { token-balance: (+ (get token-balance recipient-data) amount) }))

        (ok true)
    )
)

;; read only functions

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get resident details
(define-read-only (get-resident (resident principal))
    (map-get? residents resident)
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
    (var-get treasury-balance)
)

;; Get total proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-count)
)

;; Get total residents count
(define-read-only (get-total-residents)
    (var-get total-residents)
)

;; Get token balance for an address
(define-read-only (get-token-balance (account principal))
    (ft-get-balance governance-token account)
)

;; Get total token supply
(define-read-only (get-total-supply)
    (ft-get-supply governance-token)
)

;; Check if voting is still active for a proposal
(define-read-only (is-voting-active (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (and
            (is-eq (get status proposal) STATUS-ACTIVE)
            (<= stacks-block-height (get end-block proposal)))
        false
    )
)

;; Get voting power percentage for an account
(define-read-only (get-voting-power (account principal))
    (let
        (
            (balance (ft-get-balance governance-token account))
            (total (ft-get-supply governance-token))
        )
        (if (is-eq total u0)
            u0
            (/ (* balance u100) total)
        )
    )
)

;; private functions
;;
