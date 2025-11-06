

(define-fungible-token fire-prevention-token)

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_PROJECT_NOT_FOUND (err u103))
(define-constant ERR_CLAIM_ALREADY_PROCESSED (err u104))
(define-constant ERR_INSUFFICIENT_RISK_SCORE (err u105))
(define-constant ERR_INVALID_COORDINATES (err u106))
(define-constant ERR_PROJECT_ALREADY_EXISTS (err u107))

(define-data-var total-projects uint u0)
(define-data-var total-insurance-pool uint u0)
(define-data-var emergency-response-fund uint u0)

(define-map projects
    { project-id: uint }
    {
        owner: principal,
        location-lat: int,
        location-lon: int,
        area-hectares: uint,
        risk-score: uint,
        funding-goal: uint,
        funding-raised: uint,
        status: (string-ascii 20),
        created-at: uint,
        satellite-data-hash: (optional (buff 32))
    }
)

(define-map project-funders
    { project-id: uint, funder: principal }
    { amount: uint, tokens-earned: uint }
)

(define-map insurance-policies
    { policy-id: uint }
    {
        project-id: uint,
        insured-amount: uint,
        premium-paid: uint,
        coverage-start: uint,
        coverage-end: uint,
        status: (string-ascii 20)
    }
)

(define-map fire-risk-credits
    { owner: principal }
    { balance: uint }
)

(define-map insurance-claims
    { claim-id: uint }
    {
        policy-id: uint,
        damage-amount: uint,
        satellite-evidence: (buff 32),
        status: (string-ascii 20),
        submitted-at: uint,
        processed-at: (optional uint)
    }
)

(define-map referrals
    { user: principal }
    { referrer: (optional principal) }
)

(define-data-var next-project-id uint u1)
(define-data-var next-policy-id uint u1)
(define-data-var next-claim-id uint u1)

(define-read-only (get-project (project-id uint))
    (map-get? projects { project-id: project-id })
)

(define-read-only (get-project-funding (project-id uint) (funder principal))
    (map-get? project-funders { project-id: project-id, funder: funder })
)

(define-read-only (get-insurance-policy (policy-id uint))
    (map-get? insurance-policies { policy-id: policy-id })
)

(define-read-only (get-fire-risk-credits (owner principal))
    (default-to u0 (get balance (map-get? fire-risk-credits { owner: owner })))
)

(define-read-only (get-insurance-claim (claim-id uint))
    (map-get? insurance-claims { claim-id: claim-id })
)

(define-read-only (get-total-projects)
    (var-get total-projects)
)

(define-read-only (get-insurance-pool-balance)
    (var-get total-insurance-pool)
)

(define-read-only (get-emergency-response-fund-balance)
    (var-get emergency-response-fund)
)

(define-public (set-referrer (referrer principal))
    (begin
        (asserts! (not (is-eq referrer tx-sender)) ERR_UNAUTHORIZED)
        (map-set referrals { user: tx-sender } { referrer: (some referrer) })
        (ok true)
    )
)

(define-public (create-prevention-project (location-lat int) (location-lon int) (area-hectares uint) (funding-goal uint))
    (let ((project-id (var-get next-project-id))
          (risk-score (calculate-risk-score location-lat location-lon area-hectares)))
        (asserts! (and (>= location-lat -90000000) (<= location-lat 90000000)) ERR_INVALID_COORDINATES)
        (asserts! (and (>= location-lon -180000000) (<= location-lon 180000000)) ERR_INVALID_COORDINATES)
        (asserts! (> funding-goal u0) ERR_INVALID_AMOUNT)
        (asserts! (> area-hectares u0) ERR_INVALID_AMOUNT)
        
        (map-set projects
            { project-id: project-id }
            {
                owner: tx-sender,
                location-lat: location-lat,
                location-lon: location-lon,
                area-hectares: area-hectares,
                risk-score: risk-score,
                funding-goal: funding-goal,
                funding-raised: u0,
                status: "FUNDING",
                created-at: stacks-block-height,
                satellite-data-hash: none
            }
        )
        
        (var-set next-project-id (+ project-id u1))
        (var-set total-projects (+ (var-get total-projects) u1))
        (ok project-id)
    )
)

(define-public (fund-project (project-id uint) (amount uint))
    (let ((project (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND))
          (tokens-to-mint (calculate-token-reward amount (get risk-score project)))
          (referrer (get referrer (default-to { referrer: none } (map-get? referrals { user: tx-sender })))))
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (is-eq (get status project) "FUNDING") ERR_UNAUTHORIZED)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (try! (ft-mint? fire-prevention-token tokens-to-mint tx-sender))
        (if (is-some referrer)
            (try! (ft-mint? fire-prevention-token (/ tokens-to-mint u10) (unwrap-panic referrer)))
            true
        )
        (map-set projects
            { project-id: project-id }
            (merge project { funding-raised: (+ (get funding-raised project) amount) })
        )
        (map-set project-funders
            { project-id: project-id, funder: tx-sender }
            {
                amount: (+ amount (default-to u0 (get amount (map-get? project-funders { project-id: project-id, funder: tx-sender })))),
                tokens-earned: (+ tokens-to-mint (default-to u0 (get tokens-earned (map-get? project-funders { project-id: project-id, funder: tx-sender }))))
            }
        )
        (if (>= (+ (get funding-raised project) amount) (get funding-goal project))
            (map-set projects { project-id: project-id } (merge project { status: "ACTIVE", funding-raised: (+ (get funding-raised project) amount) }))
            true
        )
        (ok tokens-to-mint)
    )
)

(define-public (purchase-insurance (project-id uint) (coverage-amount uint) (duration-blocks uint))
    (let ((project (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND))
          (policy-id (var-get next-policy-id))
          (premium (calculate-insurance-premium coverage-amount (get risk-score project) duration-blocks)))
        
        (asserts! (is-eq (get status project) "ACTIVE") ERR_UNAUTHORIZED)
        (asserts! (> coverage-amount u0) ERR_INVALID_AMOUNT)
        (asserts! (> duration-blocks u0) ERR_INVALID_AMOUNT)
        
        (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
        
        (map-set insurance-policies
            { policy-id: policy-id }
            {
                project-id: project-id,
                insured-amount: coverage-amount,
                premium-paid: premium,
                coverage-start: stacks-block-height,
                coverage-end: (+ stacks-block-height duration-blocks),
                status: "ACTIVE"
            }
        )
        
        (var-set next-policy-id (+ policy-id u1))
        (var-set total-insurance-pool (+ (var-get total-insurance-pool) premium))
        
        (ok policy-id)
    )
)

(define-public (submit-fire-damage-claim (policy-id uint) (damage-amount uint) (satellite-evidence (buff 32)))
    (let ((policy (unwrap! (get-insurance-policy policy-id) ERR_PROJECT_NOT_FOUND))
          (claim-id (var-get next-claim-id)))
        
        (asserts! (is-eq (get status policy) "ACTIVE") ERR_UNAUTHORIZED)
        (asserts! (>= stacks-block-height (get coverage-start policy)) ERR_UNAUTHORIZED)
        (asserts! (<= stacks-block-height (get coverage-end policy)) ERR_UNAUTHORIZED)
        (asserts! (<= damage-amount (get insured-amount policy)) ERR_INVALID_AMOUNT)
        
        (map-set insurance-claims
            { claim-id: claim-id }
            {
                policy-id: policy-id,
                damage-amount: damage-amount,
                satellite-evidence: satellite-evidence,
                status: "PENDING",
                submitted-at: stacks-block-height,
                processed-at: none
            }
        )
        
        (var-set next-claim-id (+ claim-id u1))
        (ok claim-id)
    )
)

(define-public (process-insurance-claim (claim-id uint) (approved bool))
    (let ((claim (unwrap! (get-insurance-claim claim-id) ERR_PROJECT_NOT_FOUND))
          (policy (unwrap! (get-insurance-policy (get policy-id claim)) ERR_PROJECT_NOT_FOUND))
          (project (unwrap! (get-project (get project-id policy)) ERR_PROJECT_NOT_FOUND)))
        
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status claim) "PENDING") ERR_CLAIM_ALREADY_PROCESSED)
        
        (if approved
            (begin
                (try! (as-contract (stx-transfer? (get damage-amount claim) tx-sender (get owner project))))
                (map-set insurance-claims
                    { claim-id: claim-id }
                    (merge claim { status: "APPROVED", processed-at: (some stacks-block-height) })
                )
                (var-set total-insurance-pool (- (var-get total-insurance-pool) (get damage-amount claim)))
            )
            (map-set insurance-claims
                { claim-id: claim-id }
                (merge claim { status: "REJECTED", processed-at: (some stacks-block-height) })
            )
        )
        
        (ok approved)
    )
)

(define-public (update-satellite-data (project-id uint) (data-hash (buff 32)))
    (let ((project (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        
        (map-set projects
            { project-id: project-id }
            (merge project { satellite-data-hash: (some data-hash) })
        )
        
        (ok true)
    )
)

(define-public (trade-risk-credits (recipient principal) (amount uint))
    (let ((sender-balance (get-fire-risk-credits tx-sender)))
        (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        
        (map-set fire-risk-credits
            { owner: tx-sender }
            { balance: (- sender-balance amount) }
        )
        
        (map-set fire-risk-credits
            { owner: recipient }
            { balance: (+ (get-fire-risk-credits recipient) amount) }
        )
        
        (ok true)
    )
)

(define-public (mint-risk-credits (recipient principal) (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        
        (map-set fire-risk-credits
            { owner: recipient }
            { balance: (+ (get-fire-risk-credits recipient) amount) }
        )
        
        (ok true)
    )
)

(define-public (withdraw-project-funds (project-id uint))
    (let ((project (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get owner project)) ERR_UNAUTHORIZED)
        (asserts! (>= (get funding-raised project) (get funding-goal project)) ERR_INSUFFICIENT_BALANCE)
        (asserts! (is-eq (get status project) "ACTIVE") ERR_UNAUTHORIZED)
        
        (try! (as-contract (stx-transfer? (get funding-raised project) tx-sender (get owner project))))
        
        (map-set projects
            { project-id: project-id }
            (merge project { status: "COMPLETED" })
        )
        
        (ok (get funding-raised project))
    )
)

(define-read-only (calculate-risk-score (lat int) (lon int) (area uint))
    (let ((base-risk u50)
          (area-factor (/ area u10))
          (location-risk (if (and (>= lat 30000000) (<= lat 50000000)) u30 u10)))
        (+ base-risk area-factor location-risk)
    )
)

(define-read-only (calculate-token-reward (amount uint) (risk-score uint))
    (+ amount (/ (* amount risk-score) u100))
)

(define-read-only (calculate-insurance-premium (coverage-amount uint) (risk-score uint) (duration-blocks uint))
    (let ((base-rate u5)
          (risk-multiplier (+ u100 risk-score))
          (duration-factor (/ duration-blocks u1000)))
        (/ (* (* coverage-amount base-rate) risk-multiplier duration-factor) u10000)
    )
)

(define-public (get-token-name)
    (ok "Fire Prevention Token")
)

(define-public (get-token-symbol)
    (ok "FPT")
)

(define-public (get-decimals)
    (ok u6)
)

(define-public (get-balance (who principal))
    (ok (ft-get-balance fire-prevention-token who))
)

(define-public (get-total-supply)
    (ok (ft-get-supply fire-prevention-token))
)

(define-public (transfer (amount uint) (from principal) (to principal) (memo (optional (buff 34))))
    (begin
        (asserts! (or (is-eq from tx-sender) (is-eq from contract-caller)) ERR_UNAUTHORIZED)
        (ft-transfer? fire-prevention-token amount from to)
    )
)

(define-map project-validators
    { validator: principal }
    { reputation-score: uint, total-validations: uint }
)

(define-public (validate-project-completion (project-id uint) (completion-evidence (buff 32)))
    (let ((project (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND))
          (validator-info (default-to { reputation-score: u0, total-validations: u0 } 
                                     (map-get? project-validators { validator: tx-sender }))))
        
        (asserts! (is-eq (get status project) "ACTIVE") ERR_UNAUTHORIZED)
        (asserts! (>= (get reputation-score validator-info) u50) ERR_INSUFFICIENT_RISK_SCORE)
        
        (map-set projects
            { project-id: project-id }
            (merge project { 
                status: "VALIDATED",
                satellite-data-hash: (some completion-evidence)
            })
        )
        
        (map-set project-validators
            { validator: tx-sender }
            {
                reputation-score: (+ (get reputation-score validator-info) u5),
                total-validations: (+ (get total-validations validator-info) u1)
            }
        )
        
        (try! (mint-risk-credits tx-sender u100))
        
        (ok true)
    )
)

(define-public (emergency-fire-alert (project-id uint) (fire-detected-hash (buff 32)))
    (let ((project (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)

        (map-set projects
            { project-id: project-id }
            (merge project {
                status: "FIRE_DETECTED",
                satellite-data-hash: (some fire-detected-hash)
            })
        )

        (ok true)
    )
)

(define-public (contribute-to-emergency-fund (amount uint))
    (begin
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set emergency-response-fund (+ (var-get emergency-response-fund) amount))
        (ok true)
    )
)

(define-public (allocate-emergency-funds (project-id uint) (amount uint))
    (let ((project (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status project) "FIRE_DETECTED") ERR_UNAUTHORIZED)
        (asserts! (>= (var-get emergency-response-fund) amount) ERR_INSUFFICIENT_BALANCE)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (try! (as-contract (stx-transfer? amount tx-sender (get owner project))))
        (var-set emergency-response-fund (- (var-get emergency-response-fund) amount))
        (ok true)
    )
)

(define-public (distribute-prevention-rewards (project-id uint))
    (let ((project (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status project) "VALIDATED") ERR_UNAUTHORIZED)

        (try! (mint-risk-credits (get owner project) u500))

        (map-set projects
            { project-id: project-id }
            (merge project { status: "REWARDED" })
        )

        (ok true)
    )
)

(define-map token-stakes
    { staker: principal }
    { amount: uint, staked-at: uint, last-claim: uint }
)

(define-public (stake-tokens (amount uint))
    (let ((current-balance (ft-get-balance fire-prevention-token tx-sender))
          (existing-stake (default-to { amount: u0, staked-at: u0, last-claim: u0 } (map-get? token-stakes { staker: tx-sender }))))
        (asserts! (>= current-balance amount) ERR_INSUFFICIENT_BALANCE)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (try! (ft-transfer? fire-prevention-token amount tx-sender (as-contract tx-sender)))
        (map-set token-stakes
            { staker: tx-sender }
            {
                amount: (+ (get amount existing-stake) amount),
                staked-at: (if (is-eq (get amount existing-stake) u0) stacks-block-height (get staked-at existing-stake)),
                last-claim: (if (is-eq (get amount existing-stake) u0) stacks-block-height (get last-claim existing-stake))
            }
        )
        (ok true)
    )
)

(define-public (unstake-tokens (amount uint))
    (let ((stake (unwrap! (map-get? token-stakes { staker: tx-sender }) ERR_INSUFFICIENT_BALANCE)))
        (asserts! (>= (get amount stake) amount) ERR_INSUFFICIENT_BALANCE)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (try! (as-contract (ft-transfer? fire-prevention-token amount tx-sender tx-sender)))
        (map-set token-stakes
            { staker: tx-sender }
            (merge stake { amount: (- (get amount stake) amount) })
        )
        (ok true)
    )
)

(define-public (claim-staking-rewards)
    (let ((stake (unwrap! (map-get? token-stakes { staker: tx-sender }) ERR_INSUFFICIENT_BALANCE))
          (blocks-staked (- stacks-block-height (get staked-at stake)))
          (rewards (/ (* (get amount stake) blocks-staked) u1000)))
        (asserts! (> blocks-staked u0) ERR_INVALID_AMOUNT)
        (try! (mint-risk-credits tx-sender rewards))
        (map-set token-stakes
            { staker: tx-sender }
            (merge stake { last-claim: stacks-block-height })
        )
        (ok rewards)
    )
)
