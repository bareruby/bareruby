#include <cstdint>
#include "nilable.hpp"
#include "string.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_7{"n", 1};
}

namespace BareRuby::aot {
struct Object {};
::BareRuby::String* label_1(::BareRuby::aot::Object*, ::BareRuby::String*, int32_t);
::BareRuby::String* outer_2(::BareRuby::aot::Object*, ::BareRuby::String*, int32_t);
::BareRuby::String* label_1(::BareRuby::aot::Object* self_3, ::BareRuby::String* region_4, int32_t n_5) {
  ::BareRuby::moving::Room contents_11{};
  ::BareRuby::String* value_6{};
  int32_t value_8{};
  ::BareRuby::String* text_9{};
  std::array<const ::BareRuby::String*, 2> parts_10{};
  value_8 = n_5;
  text_9 = ::BareRuby::Integer::digit(value_8);
  parts_10 = {&::BareRuby::aot::string_7, text_9};
  if (contents_11.small(::BareRuby::joined_length(parts_10))) contents_11.start = __builtin_alloca(contents_11.grow());
  *region_4 = ::BareRuby::join(parts_10, contents_11.start);
  value_6 = region_4;
  ::BareRuby::moving::leave({contents_11}, value_6, region_4);
  return value_6;
}
::BareRuby::String* outer_2(::BareRuby::aot::Object* self_12, ::BareRuby::String* region_13, int32_t n_14) {
  ::BareRuby::moving::Room contents_17{};
  ::BareRuby::String* value_15{};
  ::BareRuby::String* received_16{};
  received_16 = ::BareRuby::aot::label_1(self_12, region_13, n_14);
  if (contents_17.small()) contents_17.start = __builtin_alloca(contents_17.grow());
  ::BareRuby::moving::receive(contents_17, received_16);
  value_15 = received_16;
  ::BareRuby::moving::leave({contents_17}, value_15, region_13);
  return value_15;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room contents_25{};
    ::BareRuby::moving::Room contents_27{};
    ::BareRuby::aot::Object* self_18{&main_object};
    ::BareRuby::String* a_19{};
    ::BareRuby::String* b_20{};
    ::BareRuby::String* received_24{};
    ::BareRuby::String* received_26{};
    ::BareRuby::String* arg_28{};
    ::BareRuby::String* value_29{};
    ::BareRuby::String* value_30{};
    std::array<const ::BareRuby::String*, 2> parts_31{};
    void* bytes_32{};
    ::BareRuby::String region_21{};
    ::BareRuby::String region_22{};
    ::BareRuby::String region_23{};
    received_24 = ::BareRuby::aot::label_1(self_18, &region_21, 1);
    if (contents_25.small()) contents_25.start = __builtin_alloca(contents_25.grow());
    ::BareRuby::moving::receive(contents_25, received_24);
    a_19 = received_24;
    received_26 = ::BareRuby::aot::outer_2(self_18, &region_22, 2);
    if (contents_27.small()) contents_27.start = __builtin_alloca(contents_27.grow());
    ::BareRuby::moving::receive(contents_27, received_26);
    b_20 = received_26;
    ::BareRuby::Object::show(a_19);
    ::BareRuby::Object::show(b_20);
    value_29 = a_19;
    value_30 = b_20;
    parts_31 = {value_29, value_30};
    bytes_32 = __builtin_alloca(::BareRuby::joined_length(parts_31));
    region_23 = ::BareRuby::join(parts_31, bytes_32);
    arg_28 = &region_23;
    ::BareRuby::Object::show(arg_28);
  }
}
