; id: nextCommentDepth
; claim: formal contract and trap-freedom proof for LispBounds.nextCommentDepth(depth:delta:)
; expect: sat unsat unsat unsat unsat unsat
(set-logic QF_BV)
(declare-const |depth| (_ BitVec 64))
(declare-const |delta| (_ BitVec 64))

; obligation: nextCommentDepth_non_vacuity (preconditions of `LispBounds.nextCommentDepth(depth:delta:)` are satisfiable (non-vacuous))
(push)
(assert (and (bvsge |depth| (_ bv0 64)) (bvsle |depth| (_ bv65536 64)) (bvsge |delta| (bvneg (_ bv1 64))) (bvsle |delta| (_ bv1 64))))
(check-sat)
(pop)

; obligation: nextCommentDepth_trap-freedom_1 (checked `+` does not overflow)
(push)
(assert (and (and (bvsge |depth| (_ bv0 64)) (bvsle |depth| (_ bv65536 64)) (bvsge |delta| (bvneg (_ bv1 64))) (bvsle |delta| (_ bv1 64))) (not (= (bvadd ((_ sign_extend 1) |depth|) ((_ sign_extend 1) |delta|)) ((_ sign_extend 1) ((_ extract 63 0) (bvadd ((_ sign_extend 1) |depth|) ((_ sign_extend 1) |delta|))))))))
(check-sat)
(pop)

; obligation: nextCommentDepth_ensures_1 (postcondition `result >= 0` holds on all exit paths)
(push)
(assert (and (and (bvsge |depth| (_ bv0 64)) (bvsle |depth| (_ bv65536 64)) (bvsge |delta| (bvneg (_ bv1 64))) (bvsle |delta| (_ bv1 64))) (not (bvsge (ite (bvsgt (bvadd |depth| |delta|) (_ bv0 64)) (bvadd |depth| |delta|) (_ bv0 64)) (_ bv0 64)))))
(check-sat)
(pop)

; obligation: nextCommentDepth_ensures_2 (postcondition `result <= depth + 1` holds on all exit paths)
(push)
(assert (and (and (bvsge |depth| (_ bv0 64)) (bvsle |depth| (_ bv65536 64)) (bvsge |delta| (bvneg (_ bv1 64))) (bvsle |delta| (_ bv1 64))) (not (bvsle (ite (bvsgt (bvadd |depth| |delta|) (_ bv0 64)) (bvadd |depth| |delta|) (_ bv0 64)) (bvadd |depth| (_ bv1 64))))))
(check-sat)
(pop)

; obligation: nextCommentDepth_ensures_3 (postcondition `implies(depth == 1 && delta == -1, result == 0)` holds on all exit paths)
(push)
(assert (and (and (bvsge |depth| (_ bv0 64)) (bvsle |depth| (_ bv65536 64)) (bvsge |delta| (bvneg (_ bv1 64))) (bvsle |delta| (_ bv1 64))) (not (=> (and (= |depth| (_ bv1 64)) (= |delta| (bvneg (_ bv1 64)))) (= (ite (bvsgt (bvadd |depth| |delta|) (_ bv0 64)) (bvadd |depth| |delta|) (_ bv0 64)) (_ bv0 64))))))
(check-sat)
(pop)

; obligation: nextCommentDepth_trap-freedom_2 (checked `+` does not overflow)
(push)
(assert (and (and (bvsge |depth| (_ bv0 64)) (bvsle |depth| (_ bv65536 64)) (bvsge |delta| (bvneg (_ bv1 64))) (bvsle |delta| (_ bv1 64))) (not (= (bvadd ((_ sign_extend 1) |depth|) ((_ sign_extend 1) (_ bv1 64))) ((_ sign_extend 1) ((_ extract 63 0) (bvadd ((_ sign_extend 1) |depth|) ((_ sign_extend 1) (_ bv1 64)))))))))
(check-sat)
(pop)
