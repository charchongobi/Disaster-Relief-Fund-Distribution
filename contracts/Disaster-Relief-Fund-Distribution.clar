(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-FUND-INACTIVE (err u105))
(define-constant ERR-ALREADY-DISTRIBUTED (err u106))
(define-constant ERR-NOT-ELIGIBLE (err u107))
(define-constant ERR-FUND-EXPIRED (err u108))
(define-constant ERR-FUND-STILL-ACTIVE (err u109))
(define-constant ERR-NO-DONATIONS (err u110))
(define-constant ERR-ALREADY-WITHDRAWN (err u111))

(define-data-var next-fund-id uint u1)
(define-data-var total-funds-created uint u0)
(define-data-var total-amount-donated uint u0)
(define-data-var total-amount-distributed uint u0)

(define-map funds
    { fund-id: uint }
    {
        creator: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        target-amount: uint,
        raised-amount: uint,
        distributed-amount: uint,
        is-active: bool,
        created-at: uint,
        expires-at: uint,
        beneficiary-count: uint,
    }
)

(define-map donations
    {
        fund-id: uint,
        donor: principal,
    }
    {
        amount: uint,
        donated-at: uint,
    }
)

(define-map beneficiaries
    {
        fund-id: uint,
        beneficiary: principal,
    }
    {
        is-verified: bool,
        allocation-amount: uint,
        is-distributed: bool,
        verification-data: (string-ascii 200),
        registered-at: uint,
    }
)

(define-map fund-donations-total
    { fund-id: uint }
    {
        total-donated: uint,
        donor-count: uint,
    }
)

(define-map donor-stats
    { donor: principal }
    {
        total-donated: uint,
        funds-supported: uint,
    }
)

(define-map withdrawal-claims
    {
        fund-id: uint,
        donor: principal,
    }
    {
        withdrawn-amount: uint,
        withdrawn-at: uint,
    }
)

(define-map fund-admin
    {
        fund-id: uint,
        admin: principal,
    }
    {
        can-verify: bool,
        can-distribute: bool,
    }
)

(define-public (create-fund
        (title (string-ascii 100))
        (description (string-ascii 500))
        (target-amount uint)
        (duration-blocks uint)
    )
    (let (
            (fund-id (var-get next-fund-id))
            (current-block burn-block-height)
            (expires-at (+ current-block duration-blocks))
        )
        (asserts! (> target-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> duration-blocks u0) ERR-INVALID-AMOUNT)
        (map-set funds { fund-id: fund-id } {
            creator: tx-sender,
            title: title,
            description: description,
            target-amount: target-amount,
            raised-amount: u0,
            distributed-amount: u0,
            is-active: true,
            created-at: current-block,
            expires-at: expires-at,
            beneficiary-count: u0,
        })
        (map-set fund-donations-total { fund-id: fund-id } {
            total-donated: u0,
            donor-count: u0,
        })
        (map-set fund-admin {
            fund-id: fund-id,
            admin: tx-sender,
        } {
            can-verify: true,
            can-distribute: true,
        })
        (var-set next-fund-id (+ fund-id u1))
        (var-set total-funds-created (+ (var-get total-funds-created) u1))
        (ok fund-id)
    )
)

(define-public (donate-to-fund
        (fund-id uint)
        (amount uint)
    )
    (let (
            (fund-data (unwrap! (map-get? funds { fund-id: fund-id }) ERR-NOT-FOUND))
            (donation-data (map-get? fund-donations-total { fund-id: fund-id }))
            (existing-donation (map-get? donations {
                fund-id: fund-id,
                donor: tx-sender,
            }))
            (current-block burn-block-height)
        )
        (asserts! (get is-active fund-data) ERR-FUND-INACTIVE)
        (asserts! (< current-block (get expires-at fund-data)) ERR-FUND-EXPIRED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (let (
                (new-raised-amount (+ (get raised-amount fund-data) amount))
                (donation-total (default-to {
                    total-donated: u0,
                    donor-count: u0,
                }
                    donation-data
                ))
                (is-new-donor (is-none existing-donation))
                (previous-amount (match existing-donation
                    some-donation (get amount some-donation)
                    u0
                ))
            )
            (map-set funds { fund-id: fund-id }
                (merge fund-data { raised-amount: new-raised-amount })
            )
            (map-set donations {
                fund-id: fund-id,
                donor: tx-sender,
            } {
                amount: (+ previous-amount amount),
                donated-at: current-block,
            })
            (map-set fund-donations-total { fund-id: fund-id } {
                total-donated: (+ (get total-donated donation-total) amount),
                donor-count: (if is-new-donor
                    (+ (get donor-count donation-total) u1)
                    (get donor-count donation-total)
                ),
            })
            (let ((donor-data (default-to {
                    total-donated: u0,
                    funds-supported: u0,
                }
                    (map-get? donor-stats { donor: tx-sender })
                )))
                (map-set donor-stats { donor: tx-sender } {
                    total-donated: (+ (get total-donated donor-data) amount),
                    funds-supported: (if is-new-donor
                        (+ (get funds-supported donor-data) u1)
                        (get funds-supported donor-data)
                    ),
                })
            )
            (var-set total-amount-donated
                (+ (var-get total-amount-donated) amount)
            )
            (ok true)
        )
    )
)

(define-public (register-beneficiary
        (fund-id uint)
        (beneficiary principal)
        (verification-data (string-ascii 200))
    )
    (let (
            (fund-data (unwrap! (map-get? funds { fund-id: fund-id }) ERR-NOT-FOUND))
            (admin-data (map-get? fund-admin {
                fund-id: fund-id,
                admin: tx-sender,
            }))
            (existing-beneficiary (map-get? beneficiaries {
                fund-id: fund-id,
                beneficiary: beneficiary,
            }))
        )
        (asserts!
            (or
                (is-eq tx-sender (get creator fund-data))
                (match admin-data
                    some-admin (get can-verify some-admin)
                    false
                )
            )
            ERR-UNAUTHORIZED
        )
        (asserts! (is-none existing-beneficiary) ERR-ALREADY-EXISTS)
        (asserts! (get is-active fund-data) ERR-FUND-INACTIVE)
        (map-set beneficiaries {
            fund-id: fund-id,
            beneficiary: beneficiary,
        } {
            is-verified: false,
            allocation-amount: u0,
            is-distributed: false,
            verification-data: verification-data,
            registered-at: burn-block-height,
        })
        (map-set funds { fund-id: fund-id }
            (merge fund-data { beneficiary-count: (+ (get beneficiary-count fund-data) u1) })
        )
        (ok true)
    )
)

(define-public (verify-beneficiary
        (fund-id uint)
        (beneficiary principal)
        (allocation-amount uint)
    )
    (let (
            (fund-data (unwrap! (map-get? funds { fund-id: fund-id }) ERR-NOT-FOUND))
            (beneficiary-data (unwrap!
                (map-get? beneficiaries {
                    fund-id: fund-id,
                    beneficiary: beneficiary,
                })
                ERR-NOT-FOUND
            ))
            (admin-data (map-get? fund-admin {
                fund-id: fund-id,
                admin: tx-sender,
            }))
        )
        (asserts!
            (or
                (is-eq tx-sender (get creator fund-data))
                (match admin-data
                    some-admin (get can-verify some-admin)
                    false
                )
            )
            ERR-UNAUTHORIZED
        )
        (asserts! (> allocation-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= allocation-amount (get raised-amount fund-data))
            ERR-INSUFFICIENT-FUNDS
        )
        (map-set beneficiaries {
            fund-id: fund-id,
            beneficiary: beneficiary,
        }
            (merge beneficiary-data {
                is-verified: true,
                allocation-amount: allocation-amount,
            })
        )
        (ok true)
    )
)

(define-public (distribute-funds
        (fund-id uint)
        (beneficiary principal)
    )
    (let (
            (fund-data (unwrap! (map-get? funds { fund-id: fund-id }) ERR-NOT-FOUND))
            (beneficiary-data (unwrap!
                (map-get? beneficiaries {
                    fund-id: fund-id,
                    beneficiary: beneficiary,
                })
                ERR-NOT-FOUND
            ))
            (admin-data (map-get? fund-admin {
                fund-id: fund-id,
                admin: tx-sender,
            }))
        )
        (asserts!
            (or
                (is-eq tx-sender (get creator fund-data))
                (match admin-data
                    some-admin (get can-distribute some-admin)
                    false
                )
            )
            ERR-UNAUTHORIZED
        )
        (asserts! (get is-verified beneficiary-data) ERR-NOT-ELIGIBLE)
        (asserts! (not (get is-distributed beneficiary-data))
            ERR-ALREADY-DISTRIBUTED
        )
        (asserts! (> (get allocation-amount beneficiary-data) u0)
            ERR-INVALID-AMOUNT
        )
        (let ((distribution-amount (get allocation-amount beneficiary-data)))
            (try! (as-contract (stx-transfer? distribution-amount tx-sender beneficiary)))
            (map-set beneficiaries {
                fund-id: fund-id,
                beneficiary: beneficiary,
            }
                (merge beneficiary-data { is-distributed: true })
            )
            (map-set funds { fund-id: fund-id }
                (merge fund-data { distributed-amount: (+ (get distributed-amount fund-data) distribution-amount) })
            )
            (var-set total-amount-distributed
                (+ (var-get total-amount-distributed) distribution-amount)
            )
            (ok distribution-amount)
        )
    )
)

(define-public (add-fund-admin
        (fund-id uint)
        (admin principal)
        (can-verify bool)
        (can-distribute bool)
    )
    (let ((fund-data (unwrap! (map-get? funds { fund-id: fund-id }) ERR-NOT-FOUND)))
        (asserts! (is-eq tx-sender (get creator fund-data)) ERR-UNAUTHORIZED)
        (map-set fund-admin {
            fund-id: fund-id,
            admin: admin,
        } {
            can-verify: can-verify,
            can-distribute: can-distribute,
        })
        (ok true)
    )
)

(define-public (deactivate-fund (fund-id uint))
    (let ((fund-data (unwrap! (map-get? funds { fund-id: fund-id }) ERR-NOT-FOUND)))
        (asserts! (is-eq tx-sender (get creator fund-data)) ERR-UNAUTHORIZED)
        (map-set funds { fund-id: fund-id }
            (merge fund-data { is-active: false })
        )
        (ok true)
    )
)

(define-read-only (get-fund-details (fund-id uint))
    (map-get? funds { fund-id: fund-id })
)

(define-read-only (get-beneficiary-details
        (fund-id uint)
        (beneficiary principal)
    )
    (map-get? beneficiaries {
        fund-id: fund-id,
        beneficiary: beneficiary,
    })
)

(define-read-only (get-donation-details
        (fund-id uint)
        (donor principal)
    )
    (map-get? donations {
        fund-id: fund-id,
        donor: donor,
    })
)

(define-read-only (get-fund-donation-stats (fund-id uint))
    (map-get? fund-donations-total { fund-id: fund-id })
)

(define-read-only (get-donor-stats (donor principal))
    (map-get? donor-stats { donor: donor })
)

(define-read-only (get-contract-stats)
    {
        total-funds-created: (var-get total-funds-created),
        total-amount-donated: (var-get total-amount-donated),
        total-amount-distributed: (var-get total-amount-distributed),
        next-fund-id: (var-get next-fund-id),
    }
)

(define-read-only (is-fund-admin
        (fund-id uint)
        (admin principal)
    )
    (map-get? fund-admin {
        fund-id: fund-id,
        admin: admin,
    })
)

(define-public (extend-fund
        (fund-id uint)
        (additional-blocks uint)
    )
    (let ((fund-data (unwrap! (map-get? funds { fund-id: fund-id }) ERR-NOT-FOUND)))
        (asserts! (is-eq tx-sender (get creator fund-data)) ERR-UNAUTHORIZED)
        (asserts! (get is-active fund-data) ERR-FUND-INACTIVE)
        (asserts! (> additional-blocks u0) ERR-INVALID-AMOUNT)
        (asserts! (< burn-block-height (get expires-at fund-data))
            ERR-FUND-EXPIRED
        )
        (let ((new-expiry (+ (get expires-at fund-data) additional-blocks)))
            (map-set funds { fund-id: fund-id }
                (merge fund-data { expires-at: new-expiry })
            )
            (ok new-expiry)
        )
    )
)

(define-public (withdraw-donation (fund-id uint))
    (let (
            (fund-data (unwrap! (map-get? funds { fund-id: fund-id }) ERR-NOT-FOUND))
            (donation-data (unwrap!
                (map-get? donations {
                    fund-id: fund-id,
                    donor: tx-sender,
                })
                ERR-NO-DONATIONS
            ))
            (existing-withdrawal (map-get? withdrawal-claims {
                fund-id: fund-id,
                donor: tx-sender,
            }))
            (current-block burn-block-height)
        )
        (asserts!
            (or
                (not (get is-active fund-data))
                (>= current-block (get expires-at fund-data))
            )
            ERR-FUND-STILL-ACTIVE
        )
        (asserts! (is-none existing-withdrawal) ERR-ALREADY-WITHDRAWN)
        (let (
                (donated-amount (get amount donation-data))
                (fund-raised (get raised-amount fund-data))
                (fund-distributed (get distributed-amount fund-data))
                (available-balance (- fund-raised fund-distributed))
                (refund-ratio (if (> fund-raised u0)
                    (/ (* donated-amount u1000000) fund-raised)
                    u0
                ))
                (refund-amount (/ (* available-balance refund-ratio) u1000000))
            )
            (asserts! (> refund-amount u0) ERR-INVALID-AMOUNT)
            (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
            (map-set withdrawal-claims {
                fund-id: fund-id,
                donor: tx-sender,
            } {
                withdrawn-amount: refund-amount,
                withdrawn-at: current-block,
            })
            (ok refund-amount)
        )
    )
)

(define-read-only (calculate-refund-amount
        (fund-id uint)
        (donor principal)
    )
    (match (map-get? funds { fund-id: fund-id })
        fund-data (match (map-get? donations {
            fund-id: fund-id,
            donor: donor,
        })
            donation-data (let (
                    (donated-amount (get amount donation-data))
                    (fund-raised (get raised-amount fund-data))
                    (fund-distributed (get distributed-amount fund-data))
                    (available-balance (- fund-raised fund-distributed))
                    (refund-ratio (if (> fund-raised u0)
                        (/ (* donated-amount u1000000) fund-raised)
                        u0
                    ))
                    (refund-amount (/ (* available-balance refund-ratio) u1000000))
                )
                (ok refund-amount)
            )
            ERR-NO-DONATIONS
        )
        ERR-NOT-FOUND
    )
)

(define-read-only (get-withdrawal-details
        (fund-id uint)
        (donor principal)
    )
    (map-get? withdrawal-claims {
        fund-id: fund-id,
        donor: donor,
    })
)
