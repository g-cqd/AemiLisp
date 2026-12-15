; id: depthWithinLimit
; claim: formal contract and trap-freedom proof for LispBounds.depthWithinLimit(currentDepth:maxDepth:)
; expect: sat unsat unsat unsat unsat unsat
(set-logic QF_BV)
(declare-const |currentDepth| (_ BitVec 64))
(declare-const |maxDepth| (_ BitVec 64))

; obligation: depthWithinLimit_non_vacuity (preconditions of `LispBounds.depthWithinLimit(currentDepth:maxDepth:)` are satisfiable (non-vacuous))
(push)
(assert (and (bvsge |currentDepth| (_ bv0 64)) (bvsge |maxDepth| (_ bv1 64)) (bvsle |maxDepth| (_ bv65536 64))))
(check-sat)
(pop)

; obligation: depthWithinLimit_ensures_1 (postcondition `result >= 0` holds on all exit paths)
(push)
(assert (and (and (bvsge |currentDepth| (_ bv0 64)) (bvsge |maxDepth| (_ bv1 64)) (bvsle |maxDepth| (_ bv65536 64))) (not (bvsge (ite (bvslt |currentDepth| |maxDepth|) (_ bv1 64) (_ bv0 64)) (_ bv0 64)))))
(check-sat)
(pop)

; obligation: depthWithinLimit_ensures_2 (postcondition `result <= 1` holds on all exit paths)
(push)
(assert (and (and (bvsge |currentDepth| (_ bv0 64)) (bvsge |maxDepth| (_ bv1 64)) (bvsle |maxDepth| (_ bv65536 64))) (not (bvsle (ite (bvslt |currentDepth| |maxDepth|) (_ bv1 64) (_ bv0 64)) (_ bv1 64)))))
(check-sat)
(pop)

; obligation: depthWithinLimit_ensures_3 (postcondition `implies(currentDepth >= maxDepth, result == 0)` holds on all exit paths)
(push)
(assert (and (and (bvsge |currentDepth| (_ bv0 64)) (bvsge |maxDepth| (_ bv1 64)) (bvsle |maxDepth| (_ bv65536 64))) (not (=> (bvsge |currentDepth| |maxDepth|) (= (ite (bvslt |currentDepth| |maxDepth|) (_ bv1 64) (_ bv0 64)) (_ bv0 64))))))
(check-sat)
(pop)

; obligation: depthWithinLimit_ensures_4 (postcondition `implies(result == 1, currentDepth + 1 <= maxDepth)` holds on all exit paths)
(push)
(assert (and (and (bvsge |currentDepth| (_ bv0 64)) (bvsge |maxDepth| (_ bv1 64)) (bvsle |maxDepth| (_ bv65536 64))) (not (=> (= (ite (bvslt |currentDepth| |maxDepth|) (_ bv1 64) (_ bv0 64)) (_ bv1 64)) (bvsle (bvadd |currentDepth| (_ bv1 64)) |maxDepth|)))))
(check-sat)
(pop)

; obligation: depthWithinLimit_trap-freedom_1 (checked `+` does not overflow)
(push)
(assert (and (and (and (bvsge |currentDepth| (_ bv0 64)) (bvsge |maxDepth| (_ bv1 64)) (bvsle |maxDepth| (_ bv65536 64))) (= (ite (bvslt |currentDepth| |maxDepth|) (_ bv1 64) (_ bv0 64)) (_ bv1 64))) (not (= (bvadd ((_ sign_extend 1) |currentDepth|) ((_ sign_extend 1) (_ bv1 64))) ((_ sign_extend 1) ((_ extract 63 0) (bvadd ((_ sign_extend 1) |currentDepth|) ((_ sign_extend 1) (_ bv1 64)))))))))
(check-sat)
(pop)
