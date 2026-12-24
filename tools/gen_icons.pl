#!/usr/bin/perl
# ---------------------------------------------------------------------------
# 安卓侠客 · 图标生成器（纯 Perl，无需任何第三方模块）
#
# 用法： perl tools/gen_icons.pl [输出目录]
# 默认输出到 android/app/src/main/res/mipmap-xxxhdpi
#
# 生成 5 套桌面图标（ic_launcher / ic_launcher_1..4）+ 圆形版本。
# 想换成自己的图片：把 PNG 放到工程根目录命名为 custom_icon.png，
# 构建时会由 Gradle 任务自动覆盖（见 android/app/build.gradle）。
# ---------------------------------------------------------------------------
use strict;
use warnings;

my $SIZE   = 144;
my $outdir = $ARGV[0] || 'android/app/src/main/res/mipmap-xxxhdpi';

my @variants = (
    { name => 'ic_launcher',   c1 => [ 0x6C, 0x5C, 0xE7 ], c2 => [ 0x00, 0xD2, 0xFF ], round => 1 },
    { name => 'ic_launcher_1', c1 => [ 0x2F, 0x80, 0xED ], c2 => [ 0x56, 0xCC, 0xF0 ] },
    { name => 'ic_launcher_2', c1 => [ 0x00, 0xB8, 0x94 ], c2 => [ 0xA8, 0xE0, 0x63 ] },
    { name => 'ic_launcher_3', c1 => [ 0xFF, 0x7A, 0x45 ], c2 => [ 0xFF, 0xC1, 0x5C ] },
    { name => 'ic_launcher_4', c1 => [ 0xE8, 0x43, 0x93 ], c2 => [ 0x9B, 0x59, 0xB6 ] },
);

mkdir $outdir unless -d $outdir;

for my $v (@variants) {
    my $png = render($v->{c1}, $v->{c2}, 0);
    write_png("$outdir/$v->{name}.png", $SIZE, $SIZE, $png);
    print "生成 $outdir/$v->{name}.png\n";
    if ($v->{round}) {
        my $r = render($v->{c1}, $v->{c2}, 1);
        write_png("$outdir/$v->{name}_round.png", $SIZE, $SIZE, $r);
        print "生成 $outdir/$v->{name}_round.png\n";
    }
}

# ---------------------------------------------------------------- 光栅化

sub clamp01 { my ($v) = @_; return $v < 0 ? 0 : ( $v > 1 ? 1 : $v ); }
sub cov     { return clamp01( 0.5 - $_[0] ); }

sub rrect_sdf {
    my ( $px, $py, $cx, $cy, $hw, $hh, $r ) = @_;
    my $dx = abs( $px - $cx ) - $hw + $r;
    my $dy = abs( $py - $cy ) - $hh + $r;
    my $ox = $dx > 0 ? $dx : 0;
    my $oy = $dy > 0 ? $dy : 0;
    my $in = $dx > $dy ? $dx : $dy;
    $in = $in < 0 ? $in : 0;
    return $in + sqrt( $ox * $ox + $oy * $oy ) - $r;
}

sub circle_sdf {
    my ( $px, $py, $cx, $cy, $r ) = @_;
    my $dx = $px - $cx;
    my $dy = $py - $cy;
    return sqrt( $dx * $dx + $dy * $dy ) - $r;
}

sub mix { my ( $a, $b, $t ) = @_; return int( $a + ( $b - $a ) * $t + 0.5 ); }

sub render {
    my ( $c1, $c2, $round ) = @_;
    my $n     = $SIZE;
    my $rad   = $n * 0.22;
    my $data  = '';

    for my $y ( 0 .. $n - 1 ) {
        $data .= "\x00";    # 每行 filter = 0
        my $py = $y + 0.5;
        for my $x ( 0 .. $n - 1 ) {
            my $px = $x + 0.5;

            my $a_bg;
            if ($round) {
                $a_bg = cov( circle_sdf( $px, $py, $n / 2, $n / 2, $n / 2 - 1 ) );
            }
            else {
                $a_bg = cov( rrect_sdf( $px, $py, $n / 2, $n / 2, $n / 2 - 1, $n / 2 - 1, $rad ) );
            }

            # 对角渐变
            my $t = ( $px + $py ) / ( 2 * $n );
            my @col = (
                mix( $c1->[0], $c2->[0], $t ),
                mix( $c1->[1], $c2->[1], $t ),
                mix( $c1->[2], $c2->[2], $t )
            );

            # 白色"双生方块"标记：后面一个半透，前面一个实白
            my $back  = cov( rrect_sdf( $px, $py, $n * 0.595, $n * 0.50, $n * 0.150, $n * 0.220, $n * 0.070 ) );
            my $front = cov( rrect_sdf( $px, $py, $n * 0.405, $n * 0.50, $n * 0.150, $n * 0.220, $n * 0.070 ) );

            my $ab = $back * 0.55;
            for my $i ( 0 .. 2 ) {
                $col[$i] = mix( $col[$i], 255, $ab );
            }
            for my $i ( 0 .. 2 ) {
                $col[$i] = mix( $col[$i], 255, $front );
            }

            $data .= pack( 'C4', $col[0], $col[1], $col[2], int( $a_bg * 255 + 0.999 ) );
        }
    }
    return $data;
}

# ---------------------------------------------------------------- PNG 输出

our @CRC_TABLE;

sub crc32 {
    my ($s) = @_;
    if ( !@CRC_TABLE ) {
        for my $n ( 0 .. 255 ) {
            my $c = $n;
            for ( 1 .. 8 ) {
                $c = ( $c & 1 ) ? ( 0xEDB88320 ^ ( $c >> 1 ) ) : ( $c >> 1 );
            }
            $CRC_TABLE[$n] = $c;
        }
    }
    my $c = 0xFFFFFFFF;
    for my $b ( unpack 'C*', $s ) {
        $c = $CRC_TABLE[ ( $c ^ $b ) & 0xFF ] ^ ( $c >> 8 );
    }
    return $c ^ 0xFFFFFFFF;
}

sub adler32 {
    my ($s) = @_;
    my $a = 1;
    my $b = 0;
    for my $v ( unpack 'C*', $s ) {
        $a = ( $a + $v ) % 65521;
        $b = ( $b + $a ) % 65521;
    }
    return ( $b << 16 ) | $a;
}

# zlib 流，采用 stored（不压缩）块，保证纯 Perl 也能生成 100% 合法 PNG
sub zlib_store {
    my ($data) = @_;
    my $out = "\x78\x01";
    my $len = length $data;
    my $pos = 0;
    if ( $len == 0 ) {
        $out .= "\x01\x00\x00\xFF\xFF";
    }
    while ( $pos < $len ) {
        my $chunk = substr $data, $pos, 65535;
        my $clen  = length $chunk;
        my $final = ( $pos + $clen >= $len ) ? 1 : 0;
        $out .= chr($final) . pack( 'v', $clen ) . pack( 'v', $clen ^ 0xFFFF ) . $chunk;
        $pos += $clen;
    }
    $out .= pack( 'N', adler32($data) );
    return $out;
}

sub png_chunk {
    my ( $type, $data ) = @_;
    return pack( 'N', length $data ) . $type . $data . pack( 'N', crc32( $type . $data ) );
}

sub write_png {
    my ( $file, $w, $h, $raw ) = @_;
    open my $fh, '>', $file or die "无法写入 $file: $!";
    binmode $fh;
    print $fh "\x89PNG\r\n\x1a\n";
    print $fh png_chunk( 'IHDR', pack( 'NNCCCCC', $w, $h, 8, 6, 0, 0, 0 ) );
    print $fh png_chunk( 'IDAT', zlib_store($raw) );
    print $fh png_chunk( 'IEND', '' );
    close $fh;
}
