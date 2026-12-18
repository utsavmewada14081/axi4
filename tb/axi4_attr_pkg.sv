//=============================================================================
// axi4_attr_pkg.sv
// Attribute rules shared by EVERY consumer: the transaction (constraints'
// companion checks), the slave driver, the scoreboard, coverage and the SVA
// checker. Deliberately UVM-free so the checker module can import it and so
// it can be unit-tested stand-alone. Compile it BEFORE axi4_assertions.sv
// and axi4_pkg.sv.
//
// Burst encodings are plain 2-bit literals here (00 FIXED / 01 INCR / 10 WRAP)
// because the axi4_burst_e enum lives in axi4_pkg, which compiles later.
//=============================================================================
package axi4_attr_pkg;

    //-------------------------------------------------------------------------
    // Address map  (AxREGION)
    // AxREGION is produced by the interconnect's address decode, not chosen by
    // a master, so the VIP derives it from the address instead of randomizing
    // it. Default map: four 1 GB quadrants. Edit these two functions to match
    // your SoC; the checker, slave, scoreboard and master all follow.
    //   region 0 : open
    //   region 1 : secure accesses only
    //   region 2 : privileged accesses only
    //   region 3 : data accesses only (no instruction fetch)
    //-------------------------------------------------------------------------
    function automatic bit [3:0] axi4_region_of(bit [31:0] addr);
        return {2'b00, addr[31:30]};
    endfunction

    // AxPROT: [0] 1=privileged  [1] 1=non-secure  [2] 1=instruction
    function automatic bit axi4_prot_allowed(bit [31:0] addr, bit [2:0] prot);
        case (axi4_region_of(addr))
            4'd1:    return (prot[1] == 1'b0);   // secure only
            4'd2:    return (prot[0] == 1'b1);   // privileged only
            4'd3:    return (prot[2] == 1'b0);   // data only
            default: return 1'b1;
        endcase
    endfunction

    //-------------------------------------------------------------------------
    // AxCACHE
    // Rule used by this VIP: a non-modifiable transaction (AxCACHE[1] == 0)
    // must have AxCACHE[3:2] == 00; the other combinations are reserved.
    // Confirm against the revision of the spec you verify to.
    //-------------------------------------------------------------------------
    typedef enum {
        MT_DEVICE_NB,        // 0000
        MT_DEVICE_B,         // 0001
        MT_NORMAL_NC_NB,     // 0010  normal, non-cacheable, non-bufferable
        MT_NORMAL_NC_B,      // 0011  normal, non-cacheable, bufferable
        MT_CACHEABLE,        // modifiable with an allocate/cacheable hint (AxCACHE[3:2] != 00)
        MT_RESERVED          // illegal encoding
    } axi4_mem_type_e;

    function automatic bit axi4_cache_legal(bit [3:0] cache);
        return cache[1] || (cache[3:2] == 2'b00);
    endfunction

    function automatic axi4_mem_type_e axi4_mem_type(bit [3:0] cache);
        if (!axi4_cache_legal(cache)) return MT_RESERVED;
        case (cache)
            4'b0000: return MT_DEVICE_NB;
            4'b0001: return MT_DEVICE_B;
            4'b0010: return MT_NORMAL_NC_NB;
            4'b0011: return MT_NORMAL_NC_B;
            default: return MT_CACHEABLE;
        endcase
    endfunction

    //-------------------------------------------------------------------------
    // Burst geometry
    //-------------------------------------------------------------------------
    function automatic int unsigned axi4_burst_bytes(bit [7:0] len, bit [2:0] size);
        return (int'(len) + 1) << size;
    endfunction

    function automatic bit axi4_is_pow2(int unsigned n);
        return (n != 0) && ((n & (n - 1)) == 0);
    endfunction

    // Inclusive byte range a burst can touch.
    function automatic void axi4_burst_range(bit [31:0] addr, bit [7:0] len,
                                             bit [2:0] size, bit [1:0] burst,
                                             output bit [31:0] lo, output bit [31:0] hi);
        int unsigned nb      = 1 << size;
        int unsigned total   = nb * (int'(len) + 1);
        bit [31:0]   aligned = (addr >> size) << size;
        case (burst)
            2'b00:   begin lo = addr;                    hi = aligned + nb - 1;    end  // FIXED
            2'b10:   begin lo = (addr / total) * total;  hi = lo + total - 1;      end  // WRAP
            default: begin lo = addr;                    hi = aligned + total - 1; end  // INCR
        endcase
    endfunction

    //-------------------------------------------------------------------------
    // Exclusive access (AxLOCK = 1)
    //   length rule : at most 16 transfers, total bytes a power of two, <= 128
    //   align rule  : start address aligned to the total number of bytes
    // The alignment rule is only meaningful when the length rule holds, so the
    // two are reported separately (this keeps one injected violation = one
    // assertion firing).
    //-------------------------------------------------------------------------
    function automatic bit axi4_excl_len_ok(bit [7:0] len, bit [2:0] size);
        int unsigned b = axi4_burst_bytes(len, size);
        return (len <= 8'd15) && axi4_is_pow2(b) && (b <= 128);
    endfunction

    function automatic bit axi4_excl_align_ok(bit [31:0] addr, bit [7:0] len, bit [2:0] size);
        int unsigned b = axi4_burst_bytes(len, size);
        return (addr & (b - 1)) == 32'd0;
    endfunction

    //-------------------------------------------------------------------------
    // Exclusive monitor: one reservation per ID.
    //   excl_read   (load-exclusive)  records [lo,hi] for the ID
    //   excl_write  (store-exclusive) succeeds only if that ID still holds the
    //               identical range; the ID's reservation is consumed either
    //               way, and a success also invalidates overlapping
    //               reservations of other IDs
    //   normal_write                  invalidates every overlapping reservation
    // Used by BOTH the slave driver (as the DUT behaviour) and the scoreboard
    // (as the reference). In no-DUT mode they are the same code, so that run
    // verifies the plumbing, not the rules; with a real DUT the scoreboard
    // copy is the independent reference.
    //-------------------------------------------------------------------------
    class axi4_excl_monitor;
        typedef struct { bit [31:0] lo; bit [31:0] hi; } rsv_t;
        rsv_t rsv[int];

        function void excl_read(int id, bit [31:0] lo, bit [31:0] hi);
            rsv_t r;
            r.lo = lo;  r.hi = hi;
            rsv[id] = r;
        endfunction

        function bit excl_write(int id, bit [31:0] lo, bit [31:0] hi);
            bit ok = rsv.exists(id) && (rsv[id].lo == lo) && (rsv[id].hi == hi);
            if (rsv.exists(id)) rsv.delete(id);
            if (ok) clear_overlap(lo, hi);
            return ok;
        endfunction

        function void normal_write(bit [31:0] lo, bit [31:0] hi);
            clear_overlap(lo, hi);
        endfunction

        function void clear_overlap(bit [31:0] lo, bit [31:0] hi);
            int dead[$];
            foreach (rsv[k])
                if (rsv[k].lo <= hi && lo <= rsv[k].hi) dead.push_back(k);
            foreach (dead[i]) rsv.delete(dead[i]);
        endfunction

        function bit has(int id);
            return rsv.exists(id);
        endfunction
    endclass

endpackage