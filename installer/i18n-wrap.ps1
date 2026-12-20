# بيلف كل نص عربي في السكريبت بدالة الترجمة T، باستخدام الـ parser بتاع PowerShell
#   "نص"            ->  (T "نص")
#   "نص $x و $(y)"  ->  ((T "نص {0} و {1}") -f ($x), ($(y)))
# وبيطلع قايمة بكل المفاتيح في keys.txt
param([string]$Path, [string]$KeysOut)
$src = [IO.File]::ReadAllText($Path)
$tokens = $null; $errs = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($src, [ref]$tokens, [ref]$errs)
if ($errs.Count) { throw "parse errors" }
$ar = '\p{IsArabic}'
$targets = $ast.FindAll({ param($n)
    ($n -is [System.Management.Automation.Language.ExpandableStringExpressionAst] -and $n.Value -match $ar -and $n.StringConstantType -eq 'DoubleQuoted') -or
    ($n -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $n.Value -match $ar -and $n.StringConstantType -in 'DoubleQuoted', 'SingleQuoted' -and
        -not ($n.Parent -is [System.Management.Automation.Language.ExpandableStringExpressionAst]))
}, $true) | Where-Object {
    # متلفش اللي جوه الـ T نفسها لو اتلفت قبل كده
    $par = $_.Parent; -not ($par -is [System.Management.Automation.Language.CommandAst] -and $par.GetCommandName() -eq 'T')
} | Sort-Object { $_.Extent.StartOffset } -Descending

$keys = New-Object System.Collections.Generic.List[string]
$sb = New-Object Text.StringBuilder $src
foreach ($n in $targets) {
    $text = $n.Extent.Text
    if ($n -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) {
        $base = $n.Extent.StartOffset; $inner = $text.Substring(1, $text.Length - 2)
        $parts = @(); $fmt = New-Object Text.StringBuilder; $pos = 0; $i = 0
        foreach ($ne in ($n.NestedExpressions | Sort-Object { $_.Extent.StartOffset })) {
            $s = $ne.Extent.StartOffset - $base - 1; $e = $ne.Extent.EndOffset - $base - 1
            [void]$fmt.Append($inner.Substring($pos, $s - $pos).Replace('{', '{{').Replace('}', '}}')); [void]$fmt.Append("{$i}")
            $parts += "($($ne.Extent.Text))"; $pos = $e; $i++
        }
        [void]$fmt.Append($inner.Substring($pos).Replace('{', '{{').Replace('}', '}}'))
        $f = '"' + $fmt.ToString() + '"'
        $new = "((T $f) -f " + ($parts -join ', ') + ")"
        $keys.Add($f)
    } else {
        $new = "(T $text)"; $keys.Add($text)
    }
    [void]$sb.Remove($n.Extent.StartOffset, $text.Length).Insert($n.Extent.StartOffset, $new)
}
$out = $sb.ToString()
[IO.File]::WriteAllText($Path, $out, (New-Object Text.UTF8Encoding $true))
$keys | Sort-Object -Unique | Set-Content $KeysOut -Encoding UTF8
"wrapped: $($targets.Count)  unique keys: $(($keys | Sort-Object -Unique).Count)"
