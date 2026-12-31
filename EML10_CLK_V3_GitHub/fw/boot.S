.section .init,"ax",@progbits
.global _start
.option norvc
.option norelax
_start:
    la sp, __stack_top
    call run_tests
1:  j 1b
