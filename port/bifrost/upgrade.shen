(target "core.shen")

(insert-after bifrost-check-shen-to-kl shen->kl)
(define bifrost-check-shen-to-kl
  -> (= (shen->kl [+ 1 2]) [+ 1 2]))

(insert-after (call if) bifrost-check-shen-to-kl)
(if (bifrost-check-shen-to-kl)
    (output "BIFROST-PASS shen-joy ~A~%" (version))
    (simple-error "shen-joy kernel contract failed"))
