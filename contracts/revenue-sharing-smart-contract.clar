(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_OWNER (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_PERCENTAGE (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_UNAUTHORIZED (err u105))
(define-constant ERR_NO_BENEFICIARIES (err u106))
(define-constant ERR_INVALID_AMOUNT (err u107))
(define-constant ERR_ESCROW_LOCKED (err u108))
(define-constant ERR_ESCROW_EXPIRED (err u109))
(define-constant ERR_CONDITIONS_NOT_MET (err u110))
(define-constant ERR_VESTING_ACTIVE (err u111))
(define-constant ERR_CLIFF_NOT_REACHED (err u112))
(define-constant ERR_NOTHING_TO_CLAIM (err u113))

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

(define-map escrow-agreements
    { escrow-id: uint }
    {
        payer: principal,
        payee: principal,
        amount: uint,
        release_condition: uint,
        expiry_block: uint,
        payer_approved: bool,
        payee_approved: bool,
        active: bool,
        created_at: uint
    }
)

(define-map vesting-schedules
    { schedule-id: uint }
    {
        grantor: principal,
        beneficiary: principal,
        total_amount: uint,
        claimed_amount: uint,
        start_block: uint,
        cliff_blocks: uint,
        vesting_blocks: uint,
        revoked: bool,
        created_at: uint
    }
)

(define-data-var next-pool-id uint u1)
(define-data-var next-contract-id uint u1)
(define-data-var next-escrow-id uint u1)
(define-data-var next-schedule-id uint u1)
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

(define-read-only (get-escrow-agreement (escrow-id uint))
    (map-get? escrow-agreements { escrow-id: escrow-id })
)

(define-read-only (get-vesting-schedule (schedule-id uint))
    (map-get? vesting-schedules { schedule-id: schedule-id })
)

(define-read-only (calculate-vested-amount (schedule-id uint))
    (let
        (
            (schedule-info (unwrap! (map-get? vesting-schedules { schedule-id: schedule-id }) ERR_NOT_FOUND))
            (current-block stacks-block-height)
            (start-block (get start_block schedule-info))
            (cliff-blocks (get cliff_blocks schedule-info))
            (vesting-blocks (get vesting_blocks schedule-info))
            (total-amount (get total_amount schedule-info))
            (cliff-end-block (+ start-block cliff-blocks))
            (vesting-end-block (+ start-block vesting-blocks))
        )
        (if (get revoked schedule-info)
            (ok u0)
            (if (< current-block cliff-end-block)
                (ok u0)
                (if (>= current-block vesting-end-block)
                    (ok total-amount)
                    (let
                        (
                            (elapsed-blocks (- current-block start-block))
                            (vested-amount (/ (* total-amount elapsed-blocks) vesting-blocks))
                        )
                        (ok vested-amount)
                    )
                )
            )
        )
    )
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

 (define-public (update-pool-member-share (pool-id uint) (artist principal) (new-share uint))
     (let
         (
             (caller tx-sender)
             (pool-info (unwrap! (map-get? revenue-pools { pool-id: pool-id }) ERR_NOT_FOUND))
             (member-info (unwrap! (map-get? pool-members { pool-id: pool-id, artist: artist }) ERR_NOT_FOUND))
             (old-share (get share_percentage member-info))
             (total-shares (get total_shares pool-info))
             (new-total-shares (+ (- total-shares old-share) new-share))
         )
         (asserts! (is-eq caller (get creator pool-info)) ERR_UNAUTHORIZED)
         (asserts! (get active pool-info) ERR_NOT_FOUND)
         (asserts! (<= new-share u10000) ERR_INVALID_PERCENTAGE)
         (map-set pool-members
             { pool-id: pool-id, artist: artist }
             (merge member-info { share_percentage: new-share })
         )
         (map-set revenue-pools
             { pool-id: pool-id }
             (merge pool-info { total_shares: new-total-shares })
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

(define-public (tip-artist (artist principal) (amount uint))
    (let
        (
            (artist-info (unwrap! (map-get? artists { artist: artist }) ERR_NOT_FOUND))
            (fee (var-get platform-fee))
            (platform-fee-amount (/ (* amount fee) u10000))
            (net-amount (- amount platform-fee-amount))
        )
        (asserts! (get active artist-info) ERR_NOT_FOUND)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (try! (as-contract (stx-transfer? platform-fee-amount tx-sender CONTRACT_OWNER)))
        (try! (as-contract (stx-transfer? net-amount tx-sender artist)))
        (map-set artists
            { artist: artist }
            (merge artist-info { total_earned: (+ (get total_earned artist-info) net-amount) })
        )
        (ok net-amount)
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

(define-public (create-escrow (payee principal) (amount uint) (release-condition uint) (duration-blocks uint))
    (let
        (
            (escrow-id (var-get next-escrow-id))
            (payer tx-sender)
            (expiry-block (+ stacks-block-height duration-blocks))
        )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (<= release-condition u2) ERR_INVALID_PERCENTAGE)
        (asserts! (not (is-eq payer payee)) ERR_INVALID_PERCENTAGE)
        
        (try! (stx-transfer? amount payer (as-contract tx-sender)))
        
        (map-set escrow-agreements
            { escrow-id: escrow-id }
            {
                payer: payer,
                payee: payee,
                amount: amount,
                release_condition: release-condition,
                expiry_block: expiry-block,
                payer_approved: false,
                payee_approved: false,
                active: true,
                created_at: stacks-block-height
            }
        )
        
        (var-set next-escrow-id (+ escrow-id u1))
        (ok escrow-id)
    )
)

(define-public (approve-escrow-release (escrow-id uint))
    (let
        (
            (escrow-info (unwrap! (map-get? escrow-agreements { escrow-id: escrow-id }) ERR_NOT_FOUND))
            (caller tx-sender)
        )
        (asserts! (get active escrow-info) ERR_NOT_FOUND)
        (asserts! (< stacks-block-height (get expiry_block escrow-info)) ERR_ESCROW_EXPIRED)
        (asserts! (or (is-eq caller (get payer escrow-info)) (is-eq caller (get payee escrow-info))) ERR_UNAUTHORIZED)
        
        (if (is-eq caller (get payer escrow-info))
            (map-set escrow-agreements
                { escrow-id: escrow-id }
                (merge escrow-info { payer_approved: true })
            )
            (map-set escrow-agreements
                { escrow-id: escrow-id }
                (merge escrow-info { payee_approved: true })
            )
        )
        
        (ok true)
    )
)

(define-public (release-escrow-funds (escrow-id uint))
    (let
        (
            (escrow-info (unwrap! (map-get? escrow-agreements { escrow-id: escrow-id }) ERR_NOT_FOUND))
            (caller tx-sender)
            (current-block stacks-block-height)
            (release-condition (get release_condition escrow-info))
        )
        (asserts! (get active escrow-info) ERR_NOT_FOUND)
        (asserts! (or (is-eq caller (get payer escrow-info)) (is-eq caller (get payee escrow-info))) ERR_UNAUTHORIZED)
        
        (let
            (
                (can-release
                    (if (is-eq release-condition u0)
                        (>= current-block (get expiry_block escrow-info))
                        (if (is-eq release-condition u1)
                            (get payer_approved escrow-info)
                            (and (get payer_approved escrow-info) (get payee_approved escrow-info))
                        )
                    )
                )
            )
            (asserts! can-release ERR_CONDITIONS_NOT_MET)
            
            (try! (as-contract (stx-transfer? (get amount escrow-info) tx-sender (get payee escrow-info))))
            
            (map-set escrow-agreements
                { escrow-id: escrow-id }
                (merge escrow-info { active: false })
            )
            
            (ok (get amount escrow-info))
        )
    )
)

(define-public (cancel-escrow (escrow-id uint))
    (let
        (
            (escrow-info (unwrap! (map-get? escrow-agreements { escrow-id: escrow-id }) ERR_NOT_FOUND))
            (caller tx-sender)
            (current-block stacks-block-height)
        )
        (asserts! (get active escrow-info) ERR_NOT_FOUND)
        (asserts! (is-eq caller (get payer escrow-info)) ERR_UNAUTHORIZED)
        (asserts! (>= current-block (get expiry_block escrow-info)) ERR_ESCROW_LOCKED)
        (asserts! (not (get payee_approved escrow-info)) ERR_CONDITIONS_NOT_MET)
        
        (try! (as-contract (stx-transfer? (get amount escrow-info) tx-sender (get payer escrow-info))))
        
        (map-set escrow-agreements
            { escrow-id: escrow-id }
            (merge escrow-info { active: false })
        )
        
        (ok (get amount escrow-info))
    )
)

(define-public (create-vesting-schedule (beneficiary principal) (total-amount uint) (cliff-blocks uint) (vesting-blocks uint))
    (let
        (
            (schedule-id (var-get next-schedule-id))
            (grantor tx-sender)
        )
        (asserts! (> total-amount u0) ERR_INVALID_AMOUNT)
        (asserts! (> vesting-blocks u0) ERR_INVALID_AMOUNT)
        (asserts! (<= cliff-blocks vesting-blocks) ERR_INVALID_PERCENTAGE)
        (asserts! (not (is-eq grantor beneficiary)) ERR_INVALID_PERCENTAGE)
        
        (try! (stx-transfer? total-amount grantor (as-contract tx-sender)))
        
        (map-set vesting-schedules
            { schedule-id: schedule-id }
            {
                grantor: grantor,
                beneficiary: beneficiary,
                total_amount: total-amount,
                claimed_amount: u0,
                start_block: stacks-block-height,
                cliff_blocks: cliff-blocks,
                vesting_blocks: vesting-blocks,
                revoked: false,
                created_at: stacks-block-height
            }
        )
        
        (var-set next-schedule-id (+ schedule-id u1))
        (ok schedule-id)
    )
)

(define-public (claim-vested-amount (schedule-id uint))
    (let
        (
            (schedule-info (unwrap! (map-get? vesting-schedules { schedule-id: schedule-id }) ERR_NOT_FOUND))
            (beneficiary (get beneficiary schedule-info))
            (vested-amount (unwrap! (calculate-vested-amount schedule-id) ERR_NOT_FOUND))
            (claimed-amount (get claimed_amount schedule-info))
            (claimable-amount (- vested-amount claimed-amount))
        )
        (asserts! (is-eq tx-sender beneficiary) ERR_UNAUTHORIZED)
        (asserts! (not (get revoked schedule-info)) ERR_VESTING_ACTIVE)
        (asserts! (> claimable-amount u0) ERR_NOTHING_TO_CLAIM)
        (asserts! (>= stacks-block-height (+ (get start_block schedule-info) (get cliff_blocks schedule-info))) ERR_CLIFF_NOT_REACHED)
        
        (try! (as-contract (stx-transfer? claimable-amount tx-sender beneficiary)))
        
        (map-set vesting-schedules
            { schedule-id: schedule-id }
            (merge schedule-info { claimed_amount: vested-amount })
        )
        
        (ok claimable-amount)
    )
)

(define-public (revoke-vesting (schedule-id uint))
    (let
        (
            (schedule-info (unwrap! (map-get? vesting-schedules { schedule-id: schedule-id }) ERR_NOT_FOUND))
            (grantor (get grantor schedule-info))
            (beneficiary (get beneficiary schedule-info))
            (vested-amount (unwrap! (calculate-vested-amount schedule-id) ERR_NOT_FOUND))
            (claimed-amount (get claimed_amount schedule-info))
            (total-amount (get total_amount schedule-info))
            (claimable-by-beneficiary (- vested-amount claimed-amount))
            (unvested-amount (- total-amount vested-amount))
        )
        (asserts! (is-eq tx-sender grantor) ERR_UNAUTHORIZED)
        (asserts! (not (get revoked schedule-info)) ERR_VESTING_ACTIVE)
        (asserts! (> unvested-amount u0) ERR_NOTHING_TO_CLAIM)
        
        (if (> claimable-by-beneficiary u0)
            (try! (as-contract (stx-transfer? claimable-by-beneficiary tx-sender beneficiary)))
            true
        )
        
        (try! (as-contract (stx-transfer? unvested-amount tx-sender grantor)))
        
        (map-set vesting-schedules
            { schedule-id: schedule-id }
            (merge schedule-info { 
                revoked: true,
                claimed_amount: vested-amount
            })
        )
        
        (ok unvested-amount)
    )
)

(define-public (receive-payment (amount uint))
    (begin
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (ok amount)
    )
)

(define-map operator-approvals
    { owner: principal, operator: principal }
    {
        approved: bool,
        updated_at: uint
    }
)

(define-read-only (is-operator-approved (owner principal) (operator principal))
    (let
        (
            (approval (map-get? operator-approvals { owner: owner, operator: operator }))
        )
        (if (is-some approval)
            (ok (get approved (unwrap! approval ERR_NOT_FOUND)))
            (ok false)
        )
    )
)

(define-public (set-operator-approval (operator principal) (approved bool))
    (let
        (
            (owner tx-sender)
        )
        (map-set operator-approvals
            { owner: owner, operator: operator }
            { approved: approved, updated_at: stacks-block-height }
        )
        (ok true)
    )
)

(define-public (claim-pool-earnings-for (pool-id uint) (artist principal))
    (let
        (
            (caller tx-sender)
            (approval (map-get? operator-approvals { owner: artist, operator: caller }))
            (is-approved (if (is-some approval) (get approved (unwrap! approval ERR_NOT_FOUND)) false))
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
        (asserts! (or (is-eq caller artist) is-approved) ERR_UNAUTHORIZED)
        (asserts! (> claimable-amount u0) ERR_INSUFFICIENT_BALANCE)
        (try! (as-contract (stx-transfer? claimable-amount tx-sender artist)))
        (map-set pool-members
            { pool-id: pool-id, artist: artist }
            (merge member-info { total_earned: earned-amount, available_balance: u0 })
        )
        (ok claimable-amount)
    )
)
