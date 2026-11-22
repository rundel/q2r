.onLoad = function(libname, pkgname) {
  S7::S7_on_load()
}

.onUnload = function(libpath) {
  S7::S7_on_unload()
}

# `is(...)` inside package-internal select predicates (e.g. collect_code)
# resolves via the predicate data mask, not the namespace; silence the
# static-analysis note.
utils::globalVariables("is")

# Must stay last in the collation order: removes the placeholders that
# `S7::method<-` leaves in the namespace for external generics (`print`,
# `length`, `[`, ...), which otherwise mask the base functions when passed by
# value.
S7::S7_on_build()
