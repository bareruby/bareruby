#include <cstdint>
#include "nilable.hpp"
#include "string.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_21{"", 0};
const ::BareRuby::String string_25{"(", 1};
const ::BareRuby::String string_27{"a", 1};
const ::BareRuby::String string_32{"b", 1};
const ::BareRuby::String string_36{")", 1};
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
  ::BareRuby::String* left_20{};
  if ((left_20 = ::BareRuby::aot::text_6(::BareRuby::aot::new_4(region_19, self_18->name))) != nullptr) {
    return left_20;
  } else {
    return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_21);
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_22{&main_object};
    ::BareRuby::String* arg_24{};
    ::BareRuby::aot::Pin_1* value_26{};
    ::BareRuby::aot::Pin_1 region_28{};
    ::BareRuby::String* text_29{};
    ::BareRuby::aot::Unit_2 region_30{};
    ::BareRuby::aot::Pin_1* value_31{};
    ::BareRuby::aot::Pin_1 region_33{};
    ::BareRuby::String* text_34{};
    ::BareRuby::aot::Unit_2 region_35{};
    std::array<const ::BareRuby::String*, 4> parts_37{};
    void* bytes_38{};
    ::BareRuby::String region_23{};
    value_26 = ::BareRuby::aot::new_3(&region_28, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_27));
    text_29 = ::BareRuby::aot::to_s_8(value_26, &region_30);
    value_31 = ::BareRuby::aot::new_3(&region_33, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_32));
    text_34 = ::BareRuby::aot::to_s_8(value_31, &region_35);
    parts_37 = {&::BareRuby::aot::string_25, text_29, text_34, &::BareRuby::aot::string_36};
    bytes_38 = __builtin_alloca(::BareRuby::joined_length(parts_37));
    region_23 = ::BareRuby::join(parts_37, bytes_38);
    arg_24 = &region_23;
    ::BareRuby::Object::show(arg_24);
  }
}
