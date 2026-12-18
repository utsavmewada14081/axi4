
set outfile [open "regression_summary.csv" w]
puts $outfile "test,errors,fatals"

foreach f [glob -nocomplain sim_*.log] {

    set fp [open $f r]
    set content [read $fp]
    close $fp

    set errs 0
    set fatals 0

    if {[regexp {UVM_ERROR\s*:\s*(\d+)} $content match value]} {
        set errs $value
    }

    if {[regexp {UVM_FATAL\s*:\s*(\d+)} $content match value]} {
        set fatals $value
    }

    puts $outfile "$f,$errs,$fatals"
}

close $outfile

puts "Regression summary generated: regression_summary.csv"