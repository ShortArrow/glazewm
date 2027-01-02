# Serves page.html at http://localhost:8080/ until stopped.
$page = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'page.html'))
$l = [Net.HttpListener]::new()
$l.Prefixes.Add('http://localhost:8080/')
$l.Start()
while ($true) {
  $c = $l.GetContext()
  $c.Response.ContentType = 'text/html; charset=utf-8'
  $c.Response.OutputStream.Write($page, 0, $page.Length)
  $c.Response.Close()
}
