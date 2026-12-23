# /bug - describe it and it goes off: the description and the session log
# are posted as json to the bug endpoint (oa-bug.php), which drops one file
# per report into oa-bugs/. pure posting: nothing is fetched back, you scp
# the directory over when you want to look.
# fully hermetic: fake endpoints on local sockets; the php endpoint itself
# is exercised with the local php when there is one.
use strict;
use warnings;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../lib";
use OldAgent::Util ();
use IO::Socket::INET;
use File::Spec ();

my $oa1    = "$FindBin::Bin/../oa1";
my $oa     = "$FindBin::Bin/../oa";
my $oabug  = "$FindBin::Bin/../oa-bug.php";
plan skip_all => 'oa1 not found' unless -f $oa1;
plan tests => 20;

my $dir = File::Spec->catdir(OldAgent::Util::tmpdir(), "oa-bug-$$");
mkdir $dir or die "mkdir: $!";
my $parent = $$;
END {
    if ($$ == $parent && defined $dir && -d $dir) {
        unlink glob("$dir/*");
        rmdir "$dir/phpdoc/oa-bugs" if -d "$dir/phpdoc/oa-bugs";
        rmdir "$dir/phpdoc" if -d "$dir/phpdoc";
        rmdir "$dir/home" if -d "$dir/home";
        rmdir $dir;
    }
}

sub slurp {
    my ($path) = @_;
    my $fh;
    open($fh, '<', $path) or return '';
    my $all = do { local $/; <$fh> };
    close $fh;
    return defined $all ? $all : '';
}

sub spew {
    my ($path, $text) = @_;
    my $fh;
    open($fh, '>', $path) or die "cannot write $path: $!";
    print $fh $text;
    close $fh;
}

# read one http request off a socket; returns (head, body)
sub read_request {
    my ($c) = @_;
    my ($req, $head, $body, $clen, $buf, $n);
    $req = '';
    while ($req !~ /\r\n\r\n/) {
        $n = sysread($c, $buf, 4096);
        last if !defined $n || $n == 0;
        $req .= $buf;
    }
    ($head, $body) = split(/\r\n\r\n/, $req, 2);
    ($clen) = ($head || '') =~ /Content-Length:\s*(\d+)/i;
    $body = defined $body ? $body : '';
    while (defined $clen && length($body) < $clen) {
        $n = sysread($c, $buf, 8192);
        last if !defined $n || $n == 0;
        $body .= $buf;
    }
    return ($head, $body);
}

# a one-shot http server: accepts, logs the request body to $log, answers 200
sub one_shot_server {
    my ($log) = @_;
    my $srv = IO::Socket::INET->new(
        Listen => 4, LocalAddr => '127.0.0.1', LocalPort => 0, Proto => 'tcp', ReuseAddr => 1,
    ) or die "cannot listen: $!";
    my $port = $srv->sockport;
    my $pid = fork;
    die "fork: $!" unless defined $pid;
    if (!$pid) {
        my $c = $srv->accept;
        if ($c) {
            my ($head, $body) = read_request($c);
            spew($log, $body);
            print $c "HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 15\r\n\r\noa-bug: thanks\n";
            close $c;
        }
        exit 0;
    }
    return ($srv, $port, $pid);
}

# minimal http client: returns (status, body)
sub raw_req {
    my ($port, $req) = @_;
    my $s = IO::Socket::INET->new(
        PeerAddr => "127.0.0.1:$port", Proto => 'tcp', Timeout => 10,
    ) or return (0, '');
    print $s $req;
    local $/;
    my $all = <$s>;
    close $s;
    $all = '' unless defined $all;
    my ($head, $body) = split(/\r\n\r\n/, $all, 2);
    my ($status) = ($head || '') =~ m{^HTTP/\S+ (\d{3})};
    return ($status ? $status + 0 : 0, defined $body ? $body : '');
}

# ---------------------------------------------------------------------------
# 1. oa1: /bug asks, the answer is posted with the description and the log
# ---------------------------------------------------------------------------
{
    my $log  = File::Spec->catfile($dir, 'oa1-post.log');
    my ($srv, $port, $pid) = one_shot_server($log);
    my $inf  = File::Spec->catfile($dir, 'oa1-in.txt');
    spew($inf, "/bug\nthe printer ate my job and the queue is stuck\n");
    my $out = `cd $dir && perl $oa1 --no-config --provider openai --base-url http://127.0.0.1:$port --bug-url http://127.0.0.1:$port --model fake < $inf 2>&1`;
    waitpid($pid, 0);
    close $srv;
    like($out, qr/describe the bug or what you were doing:/,
        'oa1 asks what was going on');
    like($out, qr/Thanks we'll send that and the log file off!/,
        'oa1 thanks the reporter');
    my $body = slurp($log);
    like($body, qr/"desc"\s*:\s*"the printer ate my job and the queue is stuck"/,
        'the description went out');
    like($body, qr/"edition"\s*:\s*"oa1"/, 'the report says it is oa1');
    like($body, qr/"ver"\s*:\s*"\d+\.\d+\.\d+"/, 'the report carries the version');
    like($body, qr/"log"\s*:\s*"/, 'the report carries the session log');
    like($body, qr/"provider"\s*:\s*"openai"/, 'the report says which provider');
}

# ---------------------------------------------------------------------------
# 2. oa1: nothing to say, nothing sent (a closed port would report a failure)
# ---------------------------------------------------------------------------
{
    my $srv = IO::Socket::INET->new(
        LocalAddr => '127.0.0.1', LocalPort => 0, Proto => 'tcp', ReuseAddr => 1,
    ) or die "cannot listen: $!";
    my $port = $srv->sockport;
    close $srv;    # nothing listening now: a send would fail loudly
    my $inf = File::Spec->catfile($dir, 'oa1-empty.txt');
    spew($inf, "/bug\n\n");
    my $out = `cd $dir && perl $oa1 --no-config --provider openai --base-url http://127.0.0.1:$port --bug-url http://127.0.0.1:$port --model fake < $inf 2>&1`;
    like($out, qr/\(nothing to send\)/, 'an empty description sends nothing');
    unlike($out, qr/send failed/, 'no send was attempted');
}

# ---------------------------------------------------------------------------
# 3. oa (lib): the same flow, rc file points bug_url at the fake endpoint
# ---------------------------------------------------------------------------
{
    my $log = File::Spec->catfile($dir, 'oa-post.log');
    my ($srv, $port, $pid) = one_shot_server($log);
    my $home = File::Spec->catdir($dir, 'home');
    mkdir $home or die "mkdir: $!";
    spew(File::Spec->catfile($home, '.oldagentrc'),
        "bug_url = http://127.0.0.1:$port\n");
    my $inf = File::Spec->catfile($dir, 'oa-in.txt');
    spew($inf, "/bug\nthe lib side misbehaved too\n");
    local $ENV{HOME} = $home;
    delete $ENV{OPENAI_API_KEY};
    delete $ENV{OPENROUTER_API_KEY};
    delete $ENV{ANTHROPIC_API_KEY};
    delete $ENV{GROQ_API_KEY};
    my $lib = "$FindBin::Bin/../lib";
    my $out = `cd $dir && HOME=$home perl -I$lib $oa repl < $inf 2>&1`;
    waitpid($pid, 0);
    close $srv;
    like($out, qr/describe the bug or what you were doing:/,
        'oa asks what was going on');
    like($out, qr/Thanks we'll send that and the log file off!/,
        'oa thanks the reporter');
    my $body = slurp($log);
    like($body, qr/"desc"\s*:\s*"the lib side misbehaved too"/,
        'the description went out');
    like($body, qr/"edition"\s*:\s*"oa"/, 'the report says it is oa');
    like($body, qr/"log"\s*:\s*"/, 'the report carries the session log');
}

# ---------------------------------------------------------------------------
# 4. oa-bug.php: a posted report lands in oa-bugs/ as one json file; a GET
#    is refused. skipped when there is no php on this box.
# ---------------------------------------------------------------------------
{
    my $php = OldAgent::Util::which('php');
    SKIP: {
        skip 'no php here', 6 unless $php;
        my $doc = File::Spec->catdir($dir, 'phpdoc');
        mkdir $doc or die "mkdir: $!";
        my $dest = File::Spec->catfile($doc, 'oa-bug.php');
        my $src = slurp($oabug);
        spew($dest, $src);
        my $srv = IO::Socket::INET->new(
            LocalAddr => '127.0.0.1', LocalPort => 0, Proto => 'tcp', ReuseAddr => 1,
        ) or die "cannot listen: $!";
        my $port = $srv->sockport;
        close $srv;
        my $pid = fork;
        die "fork: $!" unless defined $pid;
        if (!$pid) {
            open(STDERR, '>', File::Spec->catfile($dir, 'php-srv.log'));
            exec $php, '-S', "127.0.0.1:$port", '-t', $doc;
            exit 1;
        }
        # wait for the server to come up
        my $up = 0;
        my $i;
        for $i (1 .. 50) {
            my $s = IO::Socket::INET->new(
                PeerAddr => "127.0.0.1:$port", Proto => 'tcp', Timeout => 1,
            );
            if ($s) { $up = 1; close $s; last }
            select(undef, undef, undef, 0.1);
        }
        ok($up, 'the php endpoint came up');
        my $rep = '{"desc":"php side works","ver":"t","log":"x"}';
        my ($st, $body) = raw_req($port,
            "POST /oa-bug.php HTTP/1.0\r\nHost: 127.0.0.1\r\nContent-Type: application/json\r\nContent-Length: "
            . length($rep) . "\r\nConnection: close\r\n\r\n$rep");
        is($st, 200, 'a posted report is accepted');
        like($body, qr/thanks/, 'the endpoint says thanks');
        my @files = glob(File::Spec->catfile($doc, 'oa-bugs', '*.json'));
        is(scalar(@files), 1, 'one json file per report in oa-bugs/');
        my $file_body = @files ? slurp($files[0]) : '';
        like($file_body, qr/"desc"\s*:\s*"php side works"/,
            'the report on disk carries the description');
        my ($gst, $gbody) = raw_req($port,
            "GET /oa-bug.php HTTP/1.0\r\nHost: 127.0.0.1\r\nConnection: close\r\n\r\n");
        is($gst, 405, 'a GET is refused - pure posting');
        kill 'TERM', $pid;
        waitpid($pid, 0);
    }
}