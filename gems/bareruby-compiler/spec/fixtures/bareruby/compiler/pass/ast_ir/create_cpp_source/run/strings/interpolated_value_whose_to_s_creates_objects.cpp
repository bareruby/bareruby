#include <cstdint>
#include "nilable.hpp"
#include "string.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_23{"(", 1};
const ::BareRuby::String string_25{"a", 1};
const ::BareRuby::String string_30{"b", 1};
const ::BareRuby::String string_34{")", 1};
}

namespace BareRuby::aot {
struct Pin_1;
struct Unit_2;
struct Object {};
struct Pin_1 {
  ::BareRuby::String* name{};
};
struct Unit_2 {
  ::BareRuby::String* text{};
};
::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
::BareRuby::aot::Unit_2* new_4(::BareRuby::aot::Unit_2*, ::BareRuby::String*);
::BareRuby::String* initialize_5(::BareRuby::aot::Unit_2*, ::BareRuby::String*);
::BareRuby::String* text_6(::BareRuby::aot::Unit_2*);
::BareRuby::String* initialize_7(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
::BareRuby::String* to_s_8(::BareRuby::aot::Pin_1*, ::BareRuby::aot::Unit_2*);
::BareRuby::aot::Pin_1* new_3(::BareRuby::aot::Pin_1* region_9, ::BareRuby::String* forwarded_10) {
  *region_9 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_7(region_9, forwarded_10);
  return region_9;
}
::BareRuby::aot::Unit_2* new_4(::BareRuby::aot::Unit_2* region_11, ::BareRuby::String* forwarded_12) {
  *region_11 = ::BareRuby::aot::Unit_2{};
  ::BareRuby::aot::initialize_5(region_11, forwarded_12);
  return region_11;
}
::BareRuby::String* initialize_5(::BareRuby::aot::Unit_2* self_13, ::BareRuby::String* text_14) {
  return (self_13->text = text_14);
}
::BareRuby::String* text_6(::BareRuby::aot::Unit_2* self_15) {
  return self_15->text;
}
::BareRuby::String* initialize_7(::BareRuby::aot::Pin_1* self_16, ::BareRuby::String* name_17) {
  return (self_16->name = name_17);
}
::BareRuby::String* to_s_8(::BareRuby::aot::Pin_1* self_18, ::BareRuby::aot::Unit_2* region_19) {
  return ::BareRuby::aot::text_6(::BareRuby::aot::new_4(region_19, self_18->name));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_20{&main_object};
    ::BareRuby::String* arg_22{};
    ::BareRuby::aot::Pin_1* value_24{};
    ::BareRuby::aot::Pin_1 region_26{};
    ::BareRuby::String* text_27{};
    ::BareRuby::aot::Unit_2 region_28{};
    ::BareRuby::aot::Pin_1* value_29{};
    ::BareRuby::aot::Pin_1 region_31{};
    ::BareRuby::String* text_32{};
    ::BareRuby::aot::Unit_2 region_33{};
    std::array<const ::BareRuby::String*, 4> parts_35{};
    void* bytes_36{};
    ::BareRuby::String region_21{};
    value_24 = ::BareRuby::aot::new_3(&region_26, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_25));
    text_27 = ::BareRuby::aot::to_s_8(value_24, &region_28);
    value_29 = ::BareRuby::aot::new_3(&region_31, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_30));
    text_32 = ::BareRuby::aot::to_s_8(value_29, &region_33);
    parts_35 = {&::BareRuby::aot::string_23, text_27, text_32, &::BareRuby::aot::string_34};
    bytes_36 = __builtin_alloca(::BareRuby::joined_length(parts_35));
    region_21 = ::BareRuby::join(parts_35, bytes_36);
    arg_22 = &region_21;
    ::BareRuby::Object::show(arg_22);
  }
}
