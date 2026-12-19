# Installer registry reader. Output: md5 status model sha256 label (only the label contains spaces).
BEGIN { FS = "|" }
function fail(reason) {
    print FILENAME ": " reason > "/dev/stderr"
    exit 1
}
FNR == 1 {
    id = FILENAME
    sub(/.*\//, "", id)
    sub(/\.txt$/, "", id)
    format_ok = model_ok = 0
}
/^supported_hardware_format=/ { format_ok = ($0 == "supported_hardware_format=2") }
/^model=/ { model_ok = ($0 == "model=" id) }
/^#/ || /^[a-z_]+=/ || /^$/ { next }
{
    if (!format_ok || !model_ok) fail("expected format 2 and model=" id)
    if (NF != 10) fail("a record has " NF " fields, format 2 has 10")
    if ($1 !~ /^(validated|reported|untested)$/) fail("invalid stock status")
    if ($7 != "-") {
        if (length($7) != 64 || $7 ~ /[^0-9a-f]/) fail("invalid APP SHA-256")
        if (sha[$7]++) fail("duplicate APP SHA-256")
    }
    if ($9 != "-") {
        if (length($9) != 32 || $9 ~ /[^0-9a-f]/) fail("invalid APP MD5")
        if (md5[$9]++) fail("duplicate APP MD5")
    }
    if ($7 == "-" || $9 == "-") next
    label = $2
    sub(/ \(.*/, "", label)
    if ($10 != "-") label = label ", " $10
    print $9, $1, id, $7, label
}
