    .section .rodata
    .balign 16


    .global b198k_start
b198k_start:
    .incbin "blobs/t198k.bin"
    .global b198k_end
b198k_end:

    .global b226k_start
b226k_start:
    .incbin "blobs/t226k.bin"
    .global b226k_end
b226k_end:

    .global b236k_start
b236k_start:
    .incbin "blobs/t236k.bin"
    .global b236k_end
b236k_end:

    .global brsh_start
brsh_start:
    .incbin "blobs/rsh.bin"
    .global brsh_end
brsh_end:

    .global bsu_start
bsu_start:
    .incbin "blobs/su.bin"
    .global bsu_end
bsu_end:

    .global bns_start
bns_start:
    .incbin "blobs/ns.bin"
    .global bns_end
bns_end:

    .global bksud_start
bksud_start:
    .incbin "blobs/ksud.bin"
    .global bksud_end
bksud_end:

    .global bapk_start
bapk_start:
    .incbin "blobs/ksu.apk"
    .global bapk_end
bapk_end:

