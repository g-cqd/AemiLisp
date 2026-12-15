; id: clampedSpanEnd
; claim: formal contract and trap-freedom proof for LispBounds.clampedSpanEnd(start:length:totalBytes:)
; expect: sat unsat unsat unsat unsat
(set-logic QF_BV)
(declare-const |start| (_ BitVec 64))
(declare-const |length| (_ BitVec 64))
(declare-const |totalBytes| (_ BitVec 64))

; obligation: clampedSpanEnd_non_vacuity (preconditions of `LispBounds.clampedSpanEnd(start:length:totalBytes:)` are satisfiable (non-vacuous))
(push)
(assert (and (bvsge |totalBytes| (_ bv0 64)) (bvsle |totalBytes| (_ bv1000000000 64)) (bvsge |start| (_ bv0 64)) (bvsle |start| |totalBytes|) (bvsge |length| (_ bv0 64)) (bvsle |length| (_ bv1000000000 64))))
(check-sat)
(pop)

; obligation: clampedSpanEnd_trap-freedom_1 (checked `-` does not overflow)
(push)
(assert (and (and (bvsge |totalBytes| (_ bv0 64)) (bvsle |totalBytes| (_ bv1000000000 64)) (bvsge |start| (_ bv0 64)) (bvsle |start| |totalBytes|) (bvsge |length| (_ bv0 64)) (bvsle |length| (_ bv1000000000 64))) (not (= (bvsub ((_ sign_extend 1) |totalBytes|) ((_ sign_extend 1) |start|)) ((_ sign_extend 1) ((_ extract 63 0) (bvsub ((_ sign_extend 1) |totalBytes|) ((_ sign_extend 1) |start|))))))))
(check-sat)
(pop)

; obligation: clampedSpanEnd_trap-freedom_2 (checked `+` does not overflow)
(push)
(assert (and (and (bvsge |totalBytes| (_ bv0 64)) (bvsle |totalBytes| (_ bv1000000000 64)) (bvsge |start| (_ bv0 64)) (bvsle |start| |totalBytes|) (bvsge |length| (_ bv0 64)) (bvsle |length| (_ bv1000000000 64))) (not (= (bvadd ((_ sign_extend 1) |start|) ((_ sign_extend 1) (ite (bvsle |length| (bvsub |totalBytes| |start|)) |length| (bvsub |totalBytes| |start|)))) ((_ sign_extend 1) ((_ extract 63 0) (bvadd ((_ sign_extend 1) |start|) ((_ sign_extend 1) (ite (bvsle |length| (bvsub |totalBytes| |start|)) |length| (bvsub |totalBytes| |start|))))))))))
(check-sat)
(pop)

; obligation: clampedSpanEnd_ensures_1 (postcondition `result >= start` holds on all exit paths)
(push)
(assert (and (and (bvsge |totalBytes| (_ bv0 64)) (bvsle |totalBytes| (_ bv1000000000 64)) (bvsge |start| (_ bv0 64)) (bvsle |start| |totalBytes|) (bvsge |length| (_ bv0 64)) (bvsle |length| (_ bv1000000000 64))) (not (bvsge (bvadd |start| (ite (bvsle |length| (bvsub |totalBytes| |start|)) |length| (bvsub |totalBytes| |start|))) |start|))))
(check-sat)
(pop)

; obligation: clampedSpanEnd_ensures_2 (postcondition `result <= totalBytes` holds on all exit paths)
(push)
(assert (and (and (bvsge |totalBytes| (_ bv0 64)) (bvsle |totalBytes| (_ bv1000000000 64)) (bvsge |start| (_ bv0 64)) (bvsle |start| |totalBytes|) (bvsge |length| (_ bv0 64)) (bvsle |length| (_ bv1000000000 64))) (not (bvsle (bvadd |start| (ite (bvsle |length| (bvsub |totalBytes| |start|)) |length| (bvsub |totalBytes| |start|))) |totalBytes|))))
(check-sat)
(pop)
