# Writes Raku classes for a proto
unit class Protobuf::Generator;

use Protobuf::Model;
use Protobuf::Parser;

has $.definition;
has $.prefix = 'Proto';  # the first part of the module names

# full name => the Protobuf::Definition that has it
has %!home;

submethod TWEAK { self!find-homes with $!definition }

# Takes a file, the name of a file, or the text of a proto; and a path for imports
method read-proto($proto, |options) {
  $!definition = Protobuf::Parser.new.parse-proto: $proto, |options;
  self!find-homes;
  self
}

method !find-homes {
  %!home = self.definitions.map: { |( ( |.all-messages, |.all-enums )».full-name X=> $_ ) }
}

# How each scalar looks in Raku.  Numbers are native types, except where they can be unset or in a map.
my %native =
  |( <int32 sint32 sfixed32> X=> 'int32' ),  |( <int64 sint64 sfixed64> X=> 'int64' ),
  |( <uint32 fixed32>        X=> 'uint32' ), |( <uint64 fixed64>        X=> 'uint64' ),
  float => 'num32', double => 'num64';
my %object = |( %native.keys X=> 'Int' ), |( <float double> X=> 'Real' ),
  bool => 'Bool', string => 'Str', bytes => 'Blob';
my %default = Int => '0', Real => '0e0', Bool => 'False', Str => "''", Blob => 'Blob.new';

# These native types need no option to say how they are sent.
my $usual = set <int32 int64 uint32 uint64 float double>;

# Generated code uses these types, so nothing else can have their names.
my $type-names = set |%object.values, |%native.values, <Protobuf Supply Any Mu Nil True False>;

# An attribute with one of these names would hide a method that every object needs.
my $method-names = set <
  new bless clone defined encode decode unknown-fields protobuf-layout raku gist
  Str Bool isa does can sink WHICH WHAT WHO HOW VAR ACCEPTS BUILDALL
>;

sub type-name($name) { $name ∈ $type-names ?? $name ~ '_' !! $name }

# release_year is release-year, but track_2 stays the same: a number cannot follow a hyphen
sub attribute-name($name) {
  my $kebab = $name.subst: / <?after <[A..Z a..z 0..9]>> '_' <?before <[A..Z a..z]>> /, '-', :g;
  $kebab ∈ $method-names ?? $kebab ~ '_' !! $kebab
}

# The definition and everything it imports, with imports first
method definitions {
  sub with-imports($d) { |$d.imports.map( |*.&with-imports ), $d }
  with-imports( $!definition // die 'Nothing to generate yet, no definitions' ).unique.List
}

# common/track_list.proto is Proto::Common::TrackList.  Without a file, use the package.
method module-name($d) {
  my $path = do with $d.file { .IO.extension('').Str } else { $d.package.?subst: '.', '/', :g };
  die 'This proto has no file name or package, so there is no name for its module' without $path;
  my @parts = $path.split('/').map: *.comb( /<[A..Z a..z 0..9]>+/ )».tc.join;
  ( $!prefix || Empty, |@parts.grep( *.chars ).map: { .match(/^\d/) ?? "P$_" !! $_ } ).join: '::'
}

# The name of a type inside its own module
method local-name($type) {
  my $package = %!home{ $type.full-name }.package;
  my $name = $package ?? $type.full-name.substr: $package.chars + 1 !! $type.full-name;
  $name.split('.').map( &type-name ).join: '::'
}

method service-name($service) { type-name $service.name }

# The complete name of a type, with its module
method full-name($type) {
  self.module-name( %!home{ $type.full-name } ) ~ '::' ~ self.local-name: $type
}

# The source of a module for one definition
method module($d = $!definition) {
  my $name = self.module-name: $d;
  my @needs = self!used-types( $d ).map({ %!home{ .full-name } }).grep( * !=== $d )
    .map({ self.module-name: $_ }).unique.sort;
  ( "# Generated from { $d.file // $d.package } by protoc-raku.  Changes will be overwritten.",
    'use Protobuf::Object;',
    |@needs.map({ "need $_;" }),
    "unit module $name;",
    '',
    self!body: $d
  ).join: "\n"
}

# Write a module for each of the definitions, and return the files
method write(:$dir = 'lib', :$prefix, Bool :$replace) {
  $!prefix = $_ with $prefix;
  my %sources = self.definitions.map: { self.module-name( $_ ) => self.module: $_ };
  my %files = %sources.keys.map: { $_ => $dir.IO.add: .subst( '::', '/', :g ) ~ '.rakumod' };
  %files.sort.map: -> (:key($module), :value($file)) {
    $file.parent.mkdir;
    fail "$file exists, pass replace => true to overwrite" if !$replace && $file.IO.e;
    $file.spurt: %sources{ $module };
    $file
  }
}

method !used-types($d) {
  my @fields = $d.all-messages.map: |*.fields;
  my @endpoints = $d.services.map: |*.endpoints;
  ( |@fields».type, |@endpoints.map: { |( .request, .response ) } ).grep: * !~~ Str
}

method !body($d) {
  my @messages = $d.all-messages;
  my @parts =
    $d.enums.map({ self!enum: $_ }).join,
    @messages.map({ "class { self.local-name: $_ } \{...}\n" }).join,
    # Values are also names in a module, so each of these has its own block.
    @messages.map( |*.enums ).map({ "\{ { self!enum( $_, :nested ).chomp } }\n" }).join,
    |@messages.map({ self!class: $d, $_ }),
    |$d.services.map({ self!role: $d, $_ });
  @parts.grep( *.chars ).join: "\n"
}

method !enum($enum, :$nested) {
  my $values = $enum.values.map({ ":{ type-name .key }({ .value })" }).join: ', ';
  my $export = $nested ?? '' !! ' is export';
  "our enum { self.local-name: $enum }$export ($values);\n"
}

method !class($d, $message) {
  my $name = self.local-name: $message;
  my $export = $name.contains('::') ?? '' !! ' is export';
  my @lines = $message.fields.map: { "  { self!attribute: $d, $message, $_ }\n" };
  "class $name does Protobuf::Object$export \{\n{ @lines.join }}\n"
}

method !attribute($d, $message, $field) {
  CATCH { default { die "{ $message.full-name }.{ $field.name }: { .message }" } }
  my $name = attribute-name $field.name;
  # Rakudo cannot push numbers from 2⁶³ to a native array of unsigned numbers.
  my $boxed = $field.is-map || $field.optional || $field.oneof
    || $field.repeated && $field.type eq <uint64 fixed64>.any;
  my $native = %native{ $field.type } unless $boxed;
  my $type = $native // self!type: $d, $field.type;

  my @options = $field.number,
    ( ':optional' if $field.optional ),
    ( ":oneof<$_>" with $field.oneof ),
    ( ":{ $field.type }" if %native{ $field.type } and !$native || $field.type ∉ $usual ),
    ( ":key<{ $field.key-type }>" if $field.is-map and %native{ $field.key-type } ),
    ( ':!packed' if $field.packed === False );
  my $is-field = "is field({ @options.join: ', ' })";

  return "has $type \%.{ $name }\{{ self!type: $d, $field.key-type }\} $is-field;" if $field.is-map;
  return "has $type \@.$name $is-field;" if $field.repeated;
  $is-field ~= " = $_" with self!default: $d, $field;
  "has $type \$.$name is rw $is-field;"
}

method !type($d, $type) {
  return $_ with %object{ $type };
  die "the type $type is not defined; these imports were not found: { $d.missing.join: ', ' }"
    if $type ~~ Str && $d.missing;
  die "the type $type is not defined" if $type ~~ Str;
  %!home{ $type.full-name } === $d ?? self.local-name: $type !! self.full-name: $type
}

method !default($d, $field) {
  return Nil if $field.optional or $field.oneof or $field.type ~~ Protobuf::Message;
  return %default{ %object{ $field.type } } if $field.type ~~ Str;
  my @values := $field.type.values;
  my $first = @values.first( *.value == 0 ) // @values.head;
  "{ self!type: $d, $field.type }::{ type-name $first.key }"
}

# A service is a role, for a class that sends or answers the requests.
method !role($d, $service) {
  my @methods = $service.endpoints.map: {
    my $takes = .takes-stream ?? 'Supply $requests' !! self!type( $d, .request ) ~ ' $request';
    my $returns = .returns-stream ?? 'Supply' !! self!type( $d, .response );
    "  method { .name }($takes --> $returns) \{...}\n"
  };
  "role { self.service-name: $service } is export \{\n{ @methods.join }}\n"
}

=begin pod

=head1 NAME

Protobuf::Generator - Generate Raku classes from protobufs

=head1 TODO

more docs

=end pod

