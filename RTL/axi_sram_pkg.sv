package axi_sram_pkg;

    // ------------------------------------------------------------------------
    // AXI Configuration Parameters
    // ------------------------------------------------------------------------
    parameter int PARA_ADDR_WD = 8;
    parameter int PARA_ID_WD   = 4;
    parameter int PARA_DATA_WD = 16;
    parameter int PARA_LEN_WD  = 8;
    parameter int PARA_NUM_BANKS  = 2;
    parameter int PARA_FIFO_DEPTH   = 4;
    parameter int PARA_STRB_WD = PARA_DATA_WD / 8;

    // ------------------------------------------------------------------------
    // AXI Burst Type
    // ------------------------------------------------------------------------
    typedef enum logic [1:0] {
        FIXED = 2'b00,
        INCR  = 2'b01,
        WRAP  = 2'b10
    } aburst_t;

    // ------------------------------------------------------------------------
    // AXI Transfer Size
    // Number of bytes per transfer = 2^AxSIZE
    // ------------------------------------------------------------------------
    typedef enum logic [2:0] {
        ASIZE_BYTE      = 3'b000, // 1 byte
        ASIZE_HWORD     = 3'b001, // 2 bytes
        ASIZE_WORD      = 3'b010, // 4 bytes
        ASIZE_DWORD     = 3'b011, // 8 bytes
        ASIZE_16BYTES   = 3'b100, // 16 bytes
        ASIZE_32BYTES   = 3'b101, // 32 bytes
        ASIZE_64BYTES   = 3'b110, // 64 bytes
        ASIZE_128BYTES  = 3'b111  // 128 bytes
    } asize_t;

    // ------------------------------------------------------------------------
    // AXI Response Type
    // ------------------------------------------------------------------------
    typedef enum logic [1:0] {
        RESP_OKAY   = 2'b00,
        RESP_EXOKAY = 2'b01,
        RESP_SLVERR = 2'b10,
        RESP_DECERR = 2'b11
    } aresp_t;

    // ------------------------------------------------------------------------
    // Endianness
    // ------------------------------------------------------------------------
    typedef enum logic {
        BIG_ENDIAN    = 1'b0,
        LITTLE_ENDIAN = 1'b1
    } endian_e;


endpackage: axi_sram_pkg