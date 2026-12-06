#!/usr/bin/perl
# vpc2mak.pl - generate GNU makefiles from Source .vpc project files for native Linux (32-bit) builds.
#
# Usage: perl scripts/vpc2mak.pl [$SRCROOT] [project.vpc ...]
#   $SRCROOT   path to portal2_src-main/portal2_src-main/ (default: cwd or SRCROOT env)
#   no project args => scan whole tree for *.vpc
#
# Platform model for Linux:
#   $LINUX / $POSIX  => true
#   $WIN32/$WIN64/$X360/$PS3/$OSXALL => false
#   composited conditionals like [($LINUXALL&&!$DEDICATED)] are evaluated
#   conservatively: any boolean combo where LINUX/POSIX is true and no
#   explicitly-false platform is required => treat as included.
#
# Output:
#   one <project>.mak per source directory + a master Makefile in $SRCROOT.
#   Generated makefiles #include devtools/makefile_base_linux.mak.

use strict;
use warnings;
use File::Find;
use File::Basename;
use Cwd qw(abs_path getcwd);

# SRCROOT: first argument, or SRCROOT env var, or current directory
my $SRCROOT = $ARGV[0] // $ENV{SRCROOT} // getcwd();
$SRCROOT = abs_path($SRCROOT);
die "not a source root (no devtools/makefile_base_linux.mak)"
    unless -e "$SRCROOT/devtools/makefile_base_linux.mak";

my $CFG = $ENV{CFG} // 'release';
my $VERBOSE = $ENV{VERBOSE} // 0;

# platform booleans for Linux target
my %PLAT = (
    LINUX   => 1,
    POSIX   => 1,
    LINUX32 => 1,
    LINUX64 => 0,
    WIN32   => 0,
    WIN64   => 0,
    X360    => 0,
    PS3     => 0,
    OSXALL  => 0,
    OSX32   => 0,
    OSX64   => 0,
    DEDICATED => 0,
);

# macro substitution table (populated while parsing)
my %MACROS = (
    SRCDIR  => '.',
    OUTBINDIR => '$SRCTDIR/../game',
);

my @MAKEFILES;        # list of generated makefiles (for master Makefile)
my %DIR_WRITTEN;      # dir => "a.mak,b.mak"

#------------------------------------------------------------------------------
sub eval_cond {
    my ($cond) = @_;
    return 1 unless defined $cond && length $cond;
    $cond = '';
    # strip brackets
    my $c = $_[0];
    $c =~ s/^\[\s*//; $c =~ s/\s*\]$//;
    return 1 unless length $c;
    # Replace $NAME / NAME with boolean; then evaluate perl boolean expr.
    my $e = $c;
    $e =~ s/\$([A-Z0-9_]+)/ exists($PLAT{$1}) ? ($PLAT{$1}?'1':'0') : '0' /ge;
    $e =~ s/\b([A-Z][A-Z0-9_]*)\b/ exists($PLAT{$1}) ? ($PLAT{$1}?'1':'0') : '0' /ge;
    $e =~ s/!/ ! /g;
    $e =~ s/&&/ && /g;
    $e =~ s/\|\|/ || /g;
    $e =~ s/\s+/ /g;
    my $r = eval $e;
    return defined $r && $r ? 1 : 0;
}
#------------------------------------------------------------------------------
sub submacros {
    my ($line) = @_;
    # Only expand known macros; leave unknown $WORD intact (otherwise $File/$Lib
    # directives get mangled to "ile"/"ib").
    $line =~ s/\$\\([A-Z0-9_]+)/ exists($MACROS{$1}) ? $MACROS{$1} : "\\$1" /ge;
    $line =~ s/\$([A-Z0-9_]+)/ exists($MACROS{$1}) ? $MACROS{$1} : "\$$1" /ge;
    return $line;
}
#------------------------------------------------------------------------------
sub strip_comment {
    my ($line) = @_;
    $line =~ s/\/\/.*$//;
    return $line;
}
#------------------------------------------------------------------------------
sub clean_path {
    my ($p, $base) = @_;
    return '' unless defined $p && length $p;
    $p =~ s/\\/\//g;
    $p =~ s/^\s+//; $p =~ s/\s+$//;
    $p =~ s/^"//; $p =~ s/"$//;
    my @tries = ($p);
    push @tries, "$base/$p" if defined $base && length $base;
    push @tries, "$SRCROOT/$p";
    for my $t (@tries) {
        next unless length $t;
        my $c = abs_path($t);
        return $c if defined $c && -e $c;
    }
    return $p;
}
#------------------------------------------------------------------------------
sub parse_vpc_file {
    my ($fname, $depth, $out) = @_;
    return if $depth > 40;
    warn "DEBUG parse_vpc_file enter $fname depth=$depth\n" if $VERBOSE;
    open(my $fh, '<', $fname) or do { warn "cannot open $fname: $!\n"; return };
    my @lines = <$fh>;
    close $fh;
    my $buf = join('', @lines);
    # handle line continuations (backslash at end)
    $buf =~ s/\\\n/ /g;
    $buf =~ s/\r//g;
    # split into logical lines at semicolons is not safe inside strings; keep raw, split on newline after join
    my @logical = split(/\n/, $buf);
    warn "DEBUG parse_vpc_file $fname logical_lines=" . scalar(@logical) . "\n" if $VERBOSE;
    my $i = 0;
    while ($i < @logical) {
        my $raw = $logical[$i];
        $i++;
        $raw = strip_comment($raw);
        $raw =~ s/^\s+//; $raw =~ s/\s+$//;
        next unless length $raw;
        warn "DEBUG LINE [$raw]\n" if $VERBOSE && $raw =~ /^\$/;

        # --- directives are matched on the RAW line, BEFORE macro expansion,
        #     because submacros() would otherwise mangle $Macro/$File/$Include ---
        if ($raw =~ /^\$macro\s+(\S+)\s+"([^"]*)"\s*(\[.*\])?\s*$/i) {
            my ($name,$val,$cond) = ($1, submacros($2), $3);
            my $inc = 1;
            $inc = eval_cond($cond) if defined $cond;
            $MACROS{$name} = $val if $inc;
            next;
        }
        if ($raw =~ /^\$macrorequired\s+"([^"]+)"(?:\s+"([^"]*)")?\s*(\[.*\])?\s*$/i) {
            my ($name,$val,$cond) = ($1, submacros($2 // ''), $3);
            my $inc = 1;
            $inc = eval_cond($cond) if defined $cond;
            if ($inc && defined $val && length $val) { $MACROS{$name} = $val; }
            elsif ($inc && !exists $MACROS{$name}) { $MACROS{$name} = ''; }
            next;
        }
        if ($raw =~ /^\$include\s+"([^"]+)"\s*(\[.*\])?\s*$/i) {
            my ($incfile,$cond) = (submacros($1), $2);
            my $inc = 1;
            $inc = eval_cond($cond) if defined $cond;
            if ($inc) {
                $incfile =~ s/\\/\//g;
                my $cand = abs_path("$SRCROOT/$incfile");
                if (!(defined $cand && -e $cand)) {
                    my $dir = dirname($fname);
                    $cand = abs_path("$dir/$incfile");
                }
                if (defined $cand && -e $cand) {
                    parse_vpc_file($cand, $depth+1, $out);
                } else {
                    warn "vpc2mak: cannot open include $incfile (from $fname)\n";
                }
            }
            next;
        }
        # $Project [name] { ... }  -> collect source files
        if ($raw =~ /^\$project(?:\s+"([^"]*)")?\s*\{?\s*$/i) {
            my $pname = $1 // '';
            my $base = dirname($fname);
            parse_project_block(\@logical, \$i, $pname, $out, $base);
            next;
        }
        # $linux { ... } block - set flags
        if ($raw =~ /^\$linux\b/i) {
            parse_skip_block(\@logical, \$i);
            $out->{buildforlinux} = 1;
            next;
        }
    }
}
#------------------------------------------------------------------------------
sub parse_project_block {
    my ($lines, $idx, $pname, $out, $base) = @_;
    my $nest = 0;
    my $in_files = 0;
    my $conf_type = 'lib';
    my @srcfiles;
    my @libfiles;
    my $in_linux_only = 0;
    warn "DEBUG parse_project_block pname='$pname' base='$base' start_idx=$$idx total=" . scalar(@$lines) . "\n" if $VERBOSE;

    # consume opening brace if on same line handled by caller; count braces
    while ($$idx < @$lines) {
        my $l = $lines->[$$idx];
        $$idx++;
        $l = strip_comment($l);
        $l = submacros($l);
        $l =~ s/^\s+//; $l =~ s/\s+$//;
        next unless length $l;

        $nest++ if $l =~ /\{/;
        $nest-- if $l =~ /\}/;
        last if $nest <= 0;
        warn "DEBUG PPB line nest=$nest: [$l]\n" if $VERBOSE;

        # track configuration type
        if ($l =~ /^\$configurationtype\s+"([^"]*)"/i) {
            my $t = $1;
            $conf_type = 'dll' if $t =~ /Dynamic Library/i;
            $conf_type = 'exe' if $t =~ /Application/i;
            $conf_type = 'lib' if $t =~ /Static Library/i;
        }
        # $File "path" [cond]
        if ($l =~ /^\s*\$File\s+(.*)$/i) {
            my $rest = $1;
            # hardcoded exclusions for Linux (same as vpc2linuxmake.pl)
            next if ($rest =~ /dx9sdk/i);
            next if ($rest =~ /_360/i);
            next if ($rest =~ /xbox_console\.cpp/i);
            next if ($rest =~ /xbox_system\.cpp/i);
            next if ($rest =~ /xbox_win32stubs\.cpp/i);
            next if ($rest =~ /binkw32/i || $rest =~ /binkxenon/i);
            next if ($rest =~ /ps3_console\.cpp/i);
            next if ($rest =~ /prxexport\.cpp/i);
            my ($path, $cond) = split_cond($rest);
            my $wf = want_file($cond);
            warn "DEBUG FILE $path cond=[$cond] want=$wf\n" if $VERBOSE;
            next unless $wf;
            $path =~ s/^-//; # ignore exclusion prefix
            $path =~ s/^\s+//; $path =~ s/\s+$//;
            $path =~ s/^"//; $path =~ s/"$//;
            my $fp = clean_path($path, $base);
            warn "DEBUG   -> fp=$fp exists=" . (-e $fp ? 1 : 0) . "\n" if $VERBOSE;
            push @srcfiles, $fp if length $fp && -e $fp;
        }
        # -$File ... exclusions
        if ($l =~ /^\s*-\$File\s+(.*)$/i) {
            # exclusions: ignore
        }
        # $Lib / $ImpLib "name" [cond]  link libs
        if ($l =~ /^\s*\$I?mp?Lib\s+(.*)$/i) {
            my $rest = $1;
            my ($path, $cond) = split_cond($rest);
            next unless want_file($cond);
            $path =~ s/^\s+//; $path =~ s/\s+$//;
            $path =~ s/^"//; $path =~ s/"$//;
            push @libfiles, $path if length $path;
        }
    }
    $out->{pname} = $pname if length $pname && !length($out->{pname}//'');
    $out->{conf_type} = $conf_type unless length($out->{conf_type}//'');
    push @{ $out->{srcfiles} }, @srcfiles;
    push @{ $out->{libfiles} }, @libfiles;
    warn "DEBUG parse_project_block end pname='$pname' collected=" . scalar(@srcfiles) . " stash_src=" . scalar(@{$out->{srcfiles}}) . "\n" if $VERBOSE;
}
#------------------------------------------------------------------------------
sub split_cond {
    my ($rest) = @_;
    my $cond = '';
    if ($rest =~ s/\s*(\[.*\])\s*$//) { $cond = $1; }
    return ($rest, $cond);
}
#------------------------------------------------------------------------------
sub want_file {
    my ($cond) = @_;
    return 1 unless length $cond;
    return eval_cond($cond);
}
#------------------------------------------------------------------------------
sub parse_skip_block {
    my ($lines, $idx) = @_;
    my $nest = 0;
    while ($$idx < @$lines) {
        my $l = $lines->[$$idx]; $$idx++;
        $nest++ if $l =~ /\{/;
        $nest-- if $l =~ /\}/;
        last if $nest <= 0;
    }
}
#------------------------------------------------------------------------------
sub write_makefile {
    my ($projdir, $pname, $conf_type, $srcfiles, $libfiles, $buildforlinux) = @_;
    return unless $buildforlinux;
    my @srcs = grep { -e $_ } @$srcfiles;
    return unless @srcs;

    my $mak = "$projdir/$pname.mak";
    open(my $mh, '>', $mak) or die "cannot write $mak: $!\n";
    print $mh "NAME=$pname\n";
    print $mh "SRCROOT=$SRCROOT\n";
    print $mh "PROJDIR=$projdir\n";
    print $mh "CONFTYPE=$conf_type\n";
    print $mh "CFG=$CFG\n";

    # dedupe & filter sources
    my %seen;
    my @cpp = grep { !$seen{$_}++ && /\.(cpp|cxx|cc)$/i } @srcs;
    my @c   = grep { !$seen{$_}++ && /\.c$/i } @srcs;

    if (@cpp) {
        print $mh "CPPFILES= \\\n  ", join(" \\\n  ", @cpp), "\n";
    }
    if (@c) {
        print $mh "CFILES= \\\n  ", join(" \\\n  ", @c), "\n";
    }

    # resolve libfiles: map .lib -> lib/linux/*.a or .so
    my @resolved_libs;
    for my $lib (@$libfiles) {
        my $x = $lib;
        $x =~ s/\\/\//g;
        $x =~ s/^\s+//; $x =~ s/\s+$//;
        $x =~ s/^"//; $x =~ s/"$//;
        next unless length $x;
        my $base = basename($x);
        $base =~ s/\.(lib|a|so)$//i;
        my $lname = lc($base);
        my $static = "$SRCROOT/lib/linux/${lname}_486.a";
        my $shared = "$SRCROOT/lib/linux/${lname}_i486.so";
        if (-e $static) { push @resolved_libs, $static; }
        elsif (-e $shared) { push @resolved_libs, $shared; }
        else { push @resolved_libs, $x if -e $x; }  # only keep if it exists
    }

    # output file (base makefile links $(OUTPUTFILE) for lib/dll/exe)
    my $outputfile;
    if ($conf_type eq 'lib') {
        $outputfile = "$SRCROOT/lib/linux/${pname}_486.a";
    } elsif ($conf_type eq 'dll') {
        $outputfile = "$SRCROOT/linux/${pname}_i486.so";
    } elsif ($conf_type eq 'exe') {
        $outputfile = "$SRCROOT/linux/$pname";
    } else {
        $outputfile = "$SRCROOT/lib/linux/${pname}_486.a";
    }

    print $mh "CPPFILES= \\\n  ", join(" \\\n  ", @cpp), "\n" if @cpp;
    print $mh "CFILES= \\\n  ", join(" \\\n  ", @c), "\n" if @c;
    print $mh "LIBFILES= \\\n  ", join(" \\\n  ", @resolved_libs), "\n" if @resolved_libs;

    # standard Source include roots (make abspath resolves $SRCROOT)
    my @incdirs = ("\$(SRCROOT)/build-compat", "\$(SRCROOT)/public", "\$(SRCROOT)/public/mathlib", "\$(SRCROOT)/public/tier2",
                   "\$(SRCROOT)/common", "\$(SRCROOT)/public/tier0", "\$(SRCROOT)/public/tier1",
                   "\$(SRCROOT)/public/vstdlib", "$projdir");
    my %incseen;
    print $mh "INCLUDEDIRS = ", join(" ", grep { !$incseen{$_}++ } @incdirs), "\n";

    print $mh "\nOUTPUTFILE=$outputfile\n";

    # Windows declspec macros have no meaning on Linux; define as empty so
    # 2011-era Source headers that guard them only for WIN32 still compile.
    print $mh "DEFINES += -DDLL_IMPORT= -DDLL_EXPORT= -DDLL_CLASS_IMPORT= -DDLL_CLASS_EXPORT= -DDLL_DATA_IMPORT= -DDLL_DATA_EXPORT=\n";

    # override OBJ_DIR to a simple per-project dir and declare OBJS explicitly
    # (must be set BEFORE including base makefile so its `all:` prerequisite
    #  list is expanded with our values). base makefile uses ?= so it won't
    #  override these.
    print $mh "\nOBJ_DIR = obj\n";
    print $mh "OBJS = \$(addprefix \$(OBJ_DIR)/, \$(notdir \$(CPPFILES:.cpp=.o) \$(CFILES:.c=.o)))\n";

    print $mh "\n\# include base make file\ninclude \$(SRCROOT)/devtools/makefile_base_linux.mak\n";

    # per-object dependency rules (compilable sources only)
    for my $s (@cpp, @c) {
        my $bn = basename($s);
        $bn =~ s/\.(cpp|cxx|cc|c)$//i;
        print $mh "\$(OBJ_DIR)/$bn.o : $s\n\t\$(DO_CC)\n";
    }
    close $mh;
    push @MAKEFILES, $mak;
    $DIR_WRITTEN{$projdir} .= ",$pname.mak";
    print "wrote $mak\n" if $VERBOSE;
}
#------------------------------------------------------------------------------
sub main {
    my @targets = @ARGV;
    if (@targets) {
        for my $t (@targets) {
            my $abs = abs_path($t);
            my $st = { buildforlinux=>0, pname=>'', conf_type=>'lib', srcfiles=>[], libfiles=>[] };
            parse_vpc_file($abs, 0, $st);
            my @srcs = grep { -e $_ } @{$st->{srcfiles}};
            warn "DEBUG $File::Find::name: srcfiles=".(scalar @{$st->{srcfiles}})." pname='$st->{pname}' conf=$st->{conf_type}\n";
            if (@srcs) {
                my $pn = $st->{pname} || basename($abs,'.vpc');
                $pn =~ s/\s+/_/g;
                write_makefile(dirname($abs), $pn, $st->{conf_type}, $st->{srcfiles}, $st->{libfiles}, 1);
            }
        }
    } else {
        find({ wanted => sub {
            return unless /\.vpc$/i;
            my $st = { buildforlinux=>0, pname=>'', conf_type=>'lib', srcfiles=>[], libfiles=>[] };
            parse_vpc_file($File::Find::name, 0, $st);
            # emit if this file defined a project w/ linux-relevant sources
            my @srcs = grep { -e $_ } @{$st->{srcfiles}};
            warn "DEBUG $File::Find::name: srcfiles=".(scalar @{$st->{srcfiles}})." pname='$st->{pname}' conf=$st->{conf_type}\n";
            if (@srcs) {
                my $pn = $st->{pname} || basename($File::Find::name,'.vpc');
                $pn =~ s/\s+/_/g;
                write_makefile(dirname($File::Find::name), $pn,
                               $st->{conf_type}, $st->{srcfiles}, $st->{libfiles}, 1);
            }
        }, no_chdir => 1 }, $SRCROOT);
    }

    # master Makefile
    open(my $mm, '>', "$SRCROOT/Makefile") or die "cannot write master Makefile: $!\n";
    print $mm ".PHONY: all clean\n";
    print $mm "all:\n";
    for my $d (sort keys %DIR_WRITTEN) {
        my @mks = split(/,/, $DIR_WRITTEN{$d});
        shift @mks if @mks && !$mks[0];
        for my $m (@mks) {
            print $mm "\tmake -j\$(NPROC) -C $d -f $m all\n";
        }
    }
    print $mm "\nclean:\n";
    for my $d (sort keys %DIR_WRITTEN) {
        print $mm "\tmake -C $d clean\n";
    }
    print $mm "\nNPROC ?= \$(shell nproc)\n";
    close $mm;
    print "master Makefile written: $SRCROOT/Makefile\n";
}
main();
