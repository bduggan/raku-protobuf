# Classes written by hand, in a module, so that they are precompiled
use Protobuf::Types;
use Protobuf::Object;
unit module Handmade;

our enum Format is export (:UNKNOWN(0), :VINYL(1), :LP(1), :LOST(-1));

class Track does Protobuf::Object is export {
  has Str $.name is rw is field(2) = '';
  has Int32 $.seconds is rw is field(1) = 0;
}

class Album does Protobuf::Object is export {
  has Int32 $.id is rw is field(1) = 0;
  has Str $.title is rw is field(2) = '';
  has Track $.single is rw is field(3);
  has Track @.tracks is field(4);
  has Str @.tags is field(5);
  has Int32 @.ratings is field(6);
  has Int32 @.plays is field(7, :!packed);
  has Int32 $.year is rw is field(8, :optional);
  has Str $.url is rw is field(9, :oneof<cover>);
  has Int32 $.color is rw is field(10, :oneof<cover>);
  has Track $.sample is rw is field(11, :oneof<cover>);
  has Int32 %.charts{Str} is field(12);
  has Track %.sides{Int32} is field(13);
  has Format $.format is rw is field(14) = Format::UNKNOWN;
  has Format @.formats is field(15);
  has Float @.levels is field(16);
  has Album $.original is rw is field(17);
  has Str %.flags{Bool} is field(18);
  has Format %.shelf{Str} is field(19);
}

class Numbers does Protobuf::Object is export {
  has Int32 $.a is rw is field(1) = 0;
  has Int64 $.b is rw is field(2) = 0;
  has UInt32 $.c is rw is field(3) = 0;
  has UInt64 $.d is rw is field(4) = 0;
  has SInt32 $.e is rw is field(5) = 0;
  has SInt64 $.f is rw is field(6) = 0;
  has Bool $.g is rw is field(7) = False;
  has Fixed32 $.h is rw is field(8) = 0;
  has SFixed32 $.i is rw is field(9) = 0;
  has Float $.j is rw is field(10) = 0e0;
  has Fixed64 $.k is rw is field(11) = 0;
  has SFixed64 $.l is rw is field(12) = 0;
  has Double $.m is rw is field(13) = 0e0;
  has Str $.n is rw is field(14) = '';
  has Blob $.o is rw is field(15) = Blob.new;
}

#| A newer version of Track
class Later does Protobuf::Object is export {
  has Int32 $.id is rw is field(1) = 0;
  has Int32 $.extra is rw is field(100) = 0;
  has Str $.more is rw is field(101) = '';
  has Double $.other is rw is field(102) = 0e0;
  has Float $.small is rw is field(103) = 0e0;
}
