(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_OWNER (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_PERCENTAGE (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_UNAUTHORIZED (err u105))
(define-constant ERR_NO_BENEFICIARIES (err u106))
(define-constant ERR_INVALID_AMOUNT (err u107))

(define-map artists
    { artist: principal }
    { 
        active: bool,
        revenue_share: uint,
        total_earned: uint,
        available_balance: uint,
        joined_at: uint
    }
)

(define-map revenue-pools
    { pool-id: uint }
    {
        creator: principal,
        name: (string-ascii 100),
        total_shares: uint,
        total_revenue: uint,
        active: bool,
        created_at: uint
    }
)

(define-map pool-members
    { pool-id: uint, artist: principal }
    {
        share_percentage: uint,
        total_earned: uint,
        available_balance: uint,
        joined_at: uint
    }
)

(define-map royalty-contracts
    { contract-id: uint }
    {
        creator: principal,
        beneficiary: principal,
        percentage: uint,
        total_paid: uint,
        active: bool,
        created_at: uint
    }
)

(define-data-var next-pool-id uint u1)
(define-data-var next-contract-id uint u1)
(define-data-var platform-fee uint u250)

(define-read-only (get-artist-info (artist principal))
    (map-get? artists { artist: artist })
)

(define-read-only (get-pool-info (pool-id uint))
    (map-get? revenue-pools { pool-id: pool-id })
)

(define-read-only (get-pool-member-info (pool-id uint) (artist principal))
    (map-get? pool-members { pool-id: pool-id, artist: artist })
)

(define-read-only (get-royalty-contract (contract-id uint))
    (map-get? royalty-contracts { contract-id: contract-id })
)

(define-read-only (get-platform-fee)
    (var-get platform-fee)
)

(define-public (register-artist (revenue-share uint))
    (let
        (
            (artist tx-sender)
        )
        (asserts! (<= revenue-share u10000) ERR_INVALID_PERCENTAGE)
        (asserts! (is-none (map-get? artists { artist: artist })) ERR_ALREADY_EXISTS)
        (map-set artists
            { artist: artist }
            {
                active: true,
                revenue_share: revenue-share,
                total_earned: u0,
                available_balance: u0,
                joined_at: stacks-block-height
            }
        )
        (ok true)
    )
)

(define-public (create-revenue-pool (name (string-ascii 100)))
    (let
        (
            (pool-id (var-get next-pool-id))
            (creator tx-sender)
        )
        (map-set revenue-pools
            { pool-id: pool-id }
            {
                creator: creator,
                name: name,
                total_shares: u0,
                total_revenue: u0,
                active: true,
                created_at: stacks-block-height
            }
        )
        (var-set next-pool-id (+ pool-id u1))
        (ok pool-id)
    )
)

(define-public (join-revenue-pool (pool-id uint) (share-percentage uint))
    (let
        (
            (artist tx-sender)
            (pool-info (unwrap! (map-get? revenue-pools { pool-id: pool-id }) ERR_NOT_FOUND))
        )
        (asserts! (get active pool-info) ERR_NOT_FOUND)
        (asserts! (<= share-percentage u10000) ERR_INVALID_PERCENTAGE)
        (asserts! (is-none (map-get? pool-members { pool-id: pool-id, artist: artist })) ERR_ALREADY_EXISTS)
        
        (map-set pool-members
            { pool-id: pool-id, artist: artist }
            {
                share_percentage: share-percentage,
                total_earned: u0,
                available_balance: u0,
                joined_at: stacks-block-height
            }
        )
        
        (map-set revenue-pools
            { pool-id: pool-id }
            (merge pool-info { total_shares: (+ (get total_shares pool-info) share-percentage) })
        )
        
        (ok true)
    )
)

(define-public (create-royalty-contract (beneficiary principal) (percentage uint))
    (let
        (
            (contract-id (var-get next-contract-id))
            (creator tx-sender)
        )
        (asserts! (<= percentage u10000) ERR_INVALID_PERCENTAGE)
        (asserts! (not (is-eq creator beneficiary)) ERR_INVALID_PERCENTAGE)
        
        (map-set royalty-contracts
            { contract-id: contract-id }
            {
                creator: creator,
                beneficiary: beneficiary,
                percentage: percentage,
                total_paid: u0,
                active: true,
                created_at: stacks-block-height
            }
        )
        
        (var-set next-contract-id (+ contract-id u1))
        (ok contract-id)
    )
)

(define-public (distribute-to-pool (pool-id uint))
    (let
        (
            (pool-info (unwrap! (map-get? revenue-pools { pool-id: pool-id }) ERR_NOT_FOUND))
            (amount (stx-get-balance (as-contract tx-sender)))
            (platform-fee-amount (/ (* amount (var-get platform-fee)) u10000))
            (distributable-amount (- amount platform-fee-amount))
        )
        (asserts! (get active pool-info) ERR_NOT_FOUND)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (> (get total_shares pool-info) u0) ERR_NO_BENEFICIARIES)
        
        (try! (as-contract (stx-transfer? platform-fee-amount tx-sender CONTRACT_OWNER)))
        
        (map-set revenue-pools
            { pool-id: pool-id }
            (merge pool-info { total_revenue: (+ (get total_revenue pool-info) distributable-amount) })
        )
        
        (ok distributable-amount)
    )
)

(define-public (claim-pool-earnings (pool-id uint))
    (let
        (
            (artist tx-sender)
            (member-info (unwrap! (map-get? pool-members { pool-id: pool-id, artist: artist }) ERR_NOT_FOUND))
            (pool-info (unwrap! (map-get? revenue-pools { pool-id: pool-id }) ERR_NOT_FOUND))
            (total-revenue (get total_revenue pool-info))
            (total-shares (get total_shares pool-info))
            (artist-share (get share_percentage member-info))
            (earned-amount (/ (* total-revenue artist-share) total-shares))
            (already-earned (get total_earned member-info))
            (claimable-amount (- earned-amount already-earned))
        )
        (asserts! (get active pool-info) ERR_NOT_FOUND)
        (asserts! (> claimable-amount u0) ERR_INSUFFICIENT_BALANCE)
        
        (try! (as-contract (stx-transfer? claimable-amount tx-sender artist)))
        
        (map-set pool-members
            { pool-id: pool-id, artist: artist }
            (merge member-info { 
                total_earned: earned-amount,
                available_balance: u0
            })
        )
        
        (ok claimable-amount)
    )
)

(define-public (pay-royalty (contract-id uint))
    (let
        (
            (royalty-info (unwrap! (map-get? royalty-contracts { contract-id: contract-id }) ERR_NOT_FOUND))
            (amount (stx-get-balance (as-contract tx-sender)))
            (royalty-amount (/ (* amount (get percentage royalty-info)) u10000))
            (creator-amount (- amount royalty-amount))
        )
        (asserts! (get active royalty-info) ERR_NOT_FOUND)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (is-eq tx-sender (get creator royalty-info)) ERR_UNAUTHORIZED)
        
        (try! (as-contract (stx-transfer? royalty-amount tx-sender (get beneficiary royalty-info))))
        (try! (as-contract (stx-transfer? creator-amount tx-sender (get creator royalty-info))))
        
        (map-set royalty-contracts
            { contract-id: contract-id }
            (merge royalty-info { total_paid: (+ (get total_paid royalty-info) royalty-amount) })
        )
        
        (ok royalty-amount)
    )
)

(define-public (withdraw-artist-balance)
    (let
        (
            (artist tx-sender)
            (artist-info (unwrap! (map-get? artists { artist: artist }) ERR_NOT_FOUND))
            (balance (get available_balance artist-info))
        )
        (asserts! (get active artist-info) ERR_NOT_FOUND)
        (asserts! (> balance u0) ERR_INSUFFICIENT_BALANCE)
        
        (try! (as-contract (stx-transfer? balance tx-sender artist)))
        
        (map-set artists
            { artist: artist }
            (merge artist-info { available_balance: u0 })
        )
        
        (ok balance)
    )
)

(define-public (deactivate-pool (pool-id uint))
    (let
        (
            (pool-info (unwrap! (map-get? revenue-pools { pool-id: pool-id }) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get creator pool-info)) ERR_UNAUTHORIZED)
        (asserts! (get active pool-info) ERR_NOT_FOUND)
        
        (map-set revenue-pools
            { pool-id: pool-id }
            (merge pool-info { active: false })
        )
        
        (ok true)
    )
)

(define-public (deactivate-royalty-contract (contract-id uint))
    (let
        (
            (royalty-info (unwrap! (map-get? royalty-contracts { contract-id: contract-id }) ERR_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get creator royalty-info)) ERR_UNAUTHORIZED)
        (asserts! (get active royalty-info) ERR_NOT_FOUND)
        
        (map-set royalty-contracts
            { contract-id: contract-id }
            (merge royalty-info { active: false })
        )
        
        (ok true)
    )
)

(define-public (set-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_OWNER)
        (asserts! (<= new-fee u1000) ERR_INVALID_PERCENTAGE)
        (var-set platform-fee new-fee)
        (ok true)
    )
)

(define-public (receive-payment (amount uint))
    (begin
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (ok amount)
    )
)
