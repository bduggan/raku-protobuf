NAME
====

Protobuf::Parser - Parse protobufs

DESCRIPTION
===========

Parse protobuf definitions.

METHODS
=======

  * parse-proto('music.proto', path => ('.'))

  * parse-proto('music.proto'.IO.slurp, path => ('.'))

Parse a proto definition. Protos can also contain imports from other protos, so pass a `path` if you want to look elsewhere for the imports.

