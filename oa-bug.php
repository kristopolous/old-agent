<?php
// oa-bug.php - the receiving end of /bug in oa and oa1.
//
// pure posting: a json bug report arrives over POST and is dropped into
// oa-bugs/ as its own json file, one per report. there is no retrieval
// here on purpose - nothing lists, reads, or deletes; when you want to
// look, scp the oa-bugs directory over.
//
// deploy: drop this file wherever php runs. oa-bugs/ is created on the
// first report. reports are data, not code: keep php execution out of
// oa-bugs/ if your host lets you (on apache, an .htaccess in it with
// "php_flag engine off" does that).

$max = 262144;   // 256k: plenty for a description and a session log

$method = isset($_SERVER['REQUEST_METHOD']) ? $_SERVER['REQUEST_METHOD'] : '';
if ($method !== 'POST') {
    header('Content-Type: text/plain');
    http_response_code(405);
    echo "oa-bug: post a json report here\n";
    exit;
}

// read the body by hand so an enormous post cannot eat the box
$in = '';
$fp = fopen('php://input', 'rb');
if ($fp) {
    while (!feof($fp) && strlen($in) <= $max) {
        $chunk = fread($fp, 8192);
        if ($chunk === false || $chunk === '') break;
        $in .= $chunk;
    }
    fclose($fp);
}

if (strlen($in) > $max) {
    header('Content-Type: text/plain');
    http_response_code(413);
    echo "oa-bug: too big (max $max bytes)\n";
    exit;
}

$rep = json_decode($in, true);
if (!is_array($rep) || !count($rep)) {
    header('Content-Type: text/plain');
    http_response_code(400);
    echo "oa-bug: not a json object\n";
    exit;
}

$dir = dirname(__FILE__) . '/oa-bugs';
if (!is_dir($dir) && !@mkdir($dir, 0777, true) && !is_dir($dir)) {
    header('Content-Type: text/plain');
    http_response_code(500);
    echo "oa-bug: cannot make $dir\n";
    exit;
}

$name = sprintf('%s-%04x.json', time(), mt_rand(0, 0xffff));
$json = json_encode($rep, JSON_PRETTY_PRINT);
if ($json === false) $json = $in;
if (@file_put_contents($dir . '/' . $name, $json . "\n") === false) {
    header('Content-Type: text/plain');
    http_response_code(500);
    echo "oa-bug: cannot write $name\n";
    exit;
}

header('Content-Type: text/plain');
echo "oa-bug: thanks\n";