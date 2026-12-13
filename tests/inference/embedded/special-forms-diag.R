# #184: SpecialCallProvenance::Proven witness. Under embedded stubs this
# emits RY040; under --typeshed user-override semantics it emits nothing.
local("a") + 1L
