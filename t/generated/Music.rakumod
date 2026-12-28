# Generated from music.proto by protoc-raku.  Changes will be overwritten.
use Protobuf::Types;
use Protobuf::Object;
unit module Proto::Music;

our enum Format is export (:UNKNOWN(0), :VINYL(1), :CASSETTE(2));

class Track {...}
class Album {...}
class Search {...}

class Track does Protobuf::Object is export {
  has Str $.name is rw is field(1) = '';
  has int32 $.seconds is rw is field(2) = 0;
}

class Album does Protobuf::Object is export {
  has Str $.title is rw is field(1) = '';
  has Format $.format is rw is field(2) = Format::UNKNOWN;
  has Track @.tracks is field(3);
  has Int32 %.charts{Str} is field(4);
  has Int32 $.year is rw is field(5, :optional);
}

class Search does Protobuf::Object is export {
  has Str $.text is rw is field(1) = '';
}

role Library is export {
  method Find(Search $request --> Album) {...}
}
