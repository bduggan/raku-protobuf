use Protobuf::Model;
use Protobuf::Codec;

class Protobuf::Definition {
  has $.package;
  has @.services;
  has @.messages;
  has @.enums;
  has %.types;     # all messages and enums, by full name; also imported ones
  has @.imports;   # the definitions of imported files
  has @.missing;   # names of imports that were not found

  submethod TWEAK {
    %!types{ .key } = .value for @!imports.map: |*.types;
    @!missing = flat(@!missing, @!imports.map: |*.missing).unique;
    self!add-type: $_, $!package for flat @!messages, @!enums;
    self!link-fields: $_ for @!messages;
    self!link-endpoints;
  }

  method !add-type($type, $scope) {
    $type.full-name = ($scope, $type.name).grep( *.defined ).join: '.';
    %!types{ $type.full-name } = $type;
    return unless $type ~~ Protobuf::Message;
    self!add-type: $_, $type.full-name for flat $type.messages, $type.enums;
  }

  # Types can be used before they are defined, so linking waits for all of them.
  method !link-fields($message) {
    .type = self.find-type( .type, $message.full-name ) // .type for $message.fields;
    self!link-fields: $_ for $message.messages;
  }

  method !link-endpoints {
    for @!services.map: |*.endpoints {
      .request = self.find-type( .request, $!package ) // .request;
      .response = self.find-type( .response, $!package ) // .response;
    }
  }

  method !message($name) {
    my $type = self.find-type: $name;
    return $type if $type ~~ Protobuf::Message:D;
    die "There is no message named $name";
  }

  #| Turn a hash into bytes
  method encode($name, %values) { Protobuf::Codec.encode: self!message($name), %values }

  #| Turn bytes into a hash
  method decode($name, $bytes) { Protobuf::Codec.decode: self!message($name), $bytes }

  #| Look for a name in a scope like "package.Outer.Inner", then in the ones around it
  method find-type($name, $scope = $!package) {
    return %!types{ $name.substr: 1 } if $name.starts-with: '.';
    my @scope = .split: '.' with $scope;
    my @names = (@scope.elems ... 0).map: { ( |@scope.head($_), $name ).join: '.' };
    %!types{ @names }.first: *.defined
  }
}

class Protobuf::Actions {
  #| Takes the name of an imported file, returns its Protobuf::Definition if it can be found
  has &.load = -> $ { Nil };

  method TOP($/) {
    my @things := $<proto>.made.List;
    my @services = @things.grep( * ~~ Protobuf::Service );
    my @messages = @things.grep( * ~~ Protobuf::Message );
    my @enums = @things.grep( * ~~ Protobuf::Enum );
    my $package = $<proto><package>.head.made;
    my %found = $<proto><import>».made.unique.map: { $_ => &!load($_) };
    my @missing = %found.grep( !*.value.defined )».key.sort;
    my @imports = %found.values.grep: *.defined;
    $/.make: Protobuf::Definition.new:
      :$package, :@services, :@messages, :@enums, :@imports, :@missing;
  }

  method import($/) {
    $/.make: $<strLit>.substr: 1, *-1
  }

  method package($/) {
    $/.make: ~$<fullIdent>
  }

  method proto($/) {
    $/.make: $<topLevelDef>.map( *.made ).grep( *.defined )
  }

  method topLevelDef($/) {
    $/.make: $<service>.made // $<message>.made // $<enum>.made
  }

  method message($/) {
    $/.make: Protobuf::Message.new: name => ~$<messageName>, |$<messageBody>.made;
  }

  method messageBody($/) {
    my @fields = flat($<field>, $<mapField>, $<oneof>).sort( *.from ).map: |*.made;
    $/.make: \( :@fields, messages => $<message>».made, enums => $<enum>».made );
  }

  method enum($/) {
    $/.make: Protobuf::Enum.new: name => ~$<enumName>, values => $<enumBody><enumField>».made;
  }

  method enumField($/) {
    my $number = $<intLit>.made;
    $/.make: ~$<ident> => $<sign> ?? -$number !! $number;
  }

  sub make-field($/, |args) {
    Protobuf::Field.new:
      type => ~$<type>,
      number => $<fieldNumber><intLit>.made,
      options => $<fieldOptions>.made // %(),
      |args;
  }

  method fieldOptions($/) {
    $/.make: %( $<fieldOption>.map: { .<optionName>.trim => .<constant>.trim } );
  }

  method field($/) {
    $/.make: make-field $/, name => ~$<fieldName>, repeated => ?$<repeated>, optional => ?$<optional>;
  }

  method mapField($/) {
    $/.make: make-field $/, name => ~$<mapName>, key-type => ~$<keyType>;
  }

  method oneofField($/) {
    $/.make: make-field $/, name => ~$<fieldName>, oneof => $*ONEOF;
  }

  method oneof($/) {
    $/.make: $<oneofField>».made;
  }

  method intLit($/) {
    $/.make: $<hexLit> ?? :16(~$<hexLit>) !! $<octalLit> ?? :8(~$<octalLit>) !! +$/;
  }

  method service($/) {
    $/.make: Protobuf::Service.new: name => ~$<serviceName>, endpoints => ($<rpc>.map(*.made).grep(*.defined))
  }

  method rpc($/) {
    $/.make: Protobuf::Endpoint.new(name => ~$<rpcName>, request => $<request>.?made, response => $<response>.?made )
  }

  method messageType($/) {
    $/.make: ~$/
  }
}
