; Stage a complete raw 256/512 KiB Kickstart in idle machine HyperRAM before
; replacing the initialized splash. HyperRAM addresses are 16-bit words.
; Uses CRTROM_AUT_FILE, otherwise unused because C_CRTROMS_AUTO_NUM is zero.
LOAD_KICK_TRANSACTION INCRB
                MOVE    CONFIG_DEVH, R8
                CMP     0, @R8
                RBRA    _LKT_OPEN, !Z
                RSUB    WAIT_FOR_SD, 1
                MOVE    CONFIG_DEVH, R8
                MOVE    1, R9
                SYSCALL(f32_mnt_sd, 1)
                CMP     0, R9
                RBRA    _LKT_MOUNT_ERR, !Z
_LKT_OPEN       MOVE    CONFIG_DEVH, R8
                MOVE    CRTROM_AUT_FILE, R9
                MOVE    AEXP_KICK_NAME, R10
                XOR     R11, R11
                SYSCALL(f32_fopen, 1)
                CMP     0, R10
                RBRA    _LKT_OPEN_ERR, !Z

                MOVE    CRTROM_AUT_FILE, R0
                ADD     FAT32$FDH_SIZE_LO, R0
                CMP     0, @R0
                RBRA    _LKT_SIZE_ERR, !Z
                MOVE    CRTROM_AUT_FILE, R0
                ADD     FAT32$FDH_SIZE_HI, R0
                MOVE    @R0, R0
                CMP     4, R0
                RBRA    _LKT_SIZE_OK, Z
                CMP     8, R0
                RBRA    _LKT_SIZE_ERR, !Z
_LKT_SIZE_OK    SHL     3, R0                   ; 32 or 64 4K-word windows
                MOVE    R0, R7
                MOVE    R0, R4
                MOVE    AEXP_HMAP_MACHINE_RAM, R2
                MOVE    M2M$RAMROM_DATA, R3
                MOVE    4096, R5

_LKT_READ       MOVE    CRTROM_AUT_FILE, R8
                SYSCALL(f32_fread, 1)
                CMP     0, R10
                RBRA    _LKT_READ_ERR, !Z
                MOVE    R9, R6
                SWAP    R6, R6
                MOVE    CRTROM_AUT_FILE, R8
                SYSCALL(f32_fread, 1)
                CMP     0, R10
                RBRA    _LKT_READ_ERR, !Z
                OR      R9, R6
                MOVE    M2M$RAMROM_DEV, R8
                MOVE    M2M$HYPERRAM, @R8
                MOVE    M2M$RAMROM_4KWIN, R8
                MOVE    R2, @R8
                MOVE    R6, @R3++
                SUB     1, R5
                RBRA    _LKT_READ, !Z
                MOVE    M2M$RAMROM_DATA, R3
                MOVE    4096, R5
                ADD     1, R2
                SUB     1, R4
                RBRA    _LKT_READ, !Z
                MOVE    CRTROM_AUT_FILE, R8
                SYSCALL(f32_fread, 1)
                CMP     FAT32$EOF, R10
                RBRA    _LKT_READ_ERR, !Z

                ; Only after successful staging may the splash be overwritten.
                MOVE    AEXP_HMAP_MACHINE_RAM, R2
                MOVE    M2M$RAMROM_DATA, R3
                MOVE    R7, R4
                XOR     R5, R5
                MOVE    M2M$RAMROM_DATA, R6
_LKT_COPY       MOVE    M2M$RAMROM_DEV, R8
                MOVE    M2M$HYPERRAM, @R8
                MOVE    M2M$RAMROM_4KWIN, R8
                MOVE    R2, @R8
                MOVE    @R3++, R9
                MOVE    M2M$RAMROM_DEV, R8
                MOVE    AEXP_DEV_KICK, @R8
                MOVE    M2M$RAMROM_4KWIN, R8
                MOVE    R5, @R8
                MOVE    R9, R10
                SWAP    R10, R10
                AND     0x00FF, R10
                MOVE    R10, @R6++
                AND     0x00FF, R9
                MOVE    R9, @R6++
                CMP     0x8000, R6
                RBRA    _LKT_DST_OK, !Z
                MOVE    M2M$RAMROM_DATA, R6
                ADD     1, R5
_LKT_DST_OK     CMP     0x8000, R3
                RBRA    _LKT_COPY, !Z
                MOVE    M2M$RAMROM_DATA, R3
                ADD     1, R2
                SUB     1, R4
                RBRA    _LKT_COPY, !Z
                MOVE    _LKT_MSG_OK, R8
                SYSCALL(puts, 1)
                RBRA    _LKT_RET, 1

_LKT_MOUNT_ERR  MOVE    R9, R10
                MOVE    _LKT_MSG_MOUNT, R8
                RBRA    _LKT_ERROR, 1
_LKT_OPEN_ERR   MOVE    _LKT_MSG_OPEN, R8
                RBRA    _LKT_ERROR, 1
_LKT_SIZE_ERR   MOVE    _LKT_MSG_SIZE, R8
                XOR     R10, R10
                RBRA    _LKT_ERROR, 1
_LKT_READ_ERR   MOVE    _LKT_MSG_READ, R8
_LKT_ERROR      MOVE    R10, R7
                SYSCALL(puts, 1)
                MOVE    R7, R8
                SYSCALL(puthex, 1)
                SYSCALL(crlf, 1)
_LKT_RET        DECRB
                RET

_LKT_MSG_OK     .ASCII_W "Kickstart loaded from SD.\n"
_LKT_MSG_MOUNT  .ASCII_W "Kickstart: SD mount failed; using built-in splash: "
_LKT_MSG_OPEN   .ASCII_W "Kickstart: file open failed; using built-in splash: "
_LKT_MSG_SIZE   .ASCII_W "Kickstart: invalid size; using built-in splash: "
_LKT_MSG_READ   .ASCII_W "Kickstart: read failed; using built-in splash: "
