#include <cstdint>
#include "nilable.hpp"
#include "string.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_4{"", 0};
const ::BareRuby::String string_12{"c", 1};
const ::BareRuby::String string_16{"d", 1};
const ::BareRuby::String string_27{"<", 1};
const ::BareRuby::String string_32{"\012", 1};
const ::BareRuby::String string_35{">", 1};
const ::BareRuby::String string_40{"a", 1};
const ::BareRuby::String string_41{"-", 1};
const ::BareRuby::String string_44{"b", 1};
const ::BareRuby::String string_53{"[", 1};
const ::BareRuby::String string_58{"\303\251", 2};
const ::BareRuby::String string_59{"]", 1};
const ::BareRuby::String string_63{"e", 1};
}

namespace BareRuby::aot {
struct Object {};
::BareRuby::String* to_s_1();
::BareRuby::String* step_2(::BareRuby::aot::Object*, ::BareRuby::String*);
void leave_3(::BareRuby::aot::Object*, int32_t);
::BareRuby::String* to_s_1() {
  return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_4);
}
::BareRuby::String* step_2(::BareRuby::aot::Object* self_5, ::BareRuby::String* text_6) {
  ::BareRuby::Object::show(text_6);
  return text_6;
}
void leave_3(::BareRuby::aot::Object* self_7, int32_t number_8) {
  ::BareRuby::String* arg_10{};
  ::BareRuby::String* value_11{};
  int32_t value_13{};
  ::BareRuby::String* text_14{};
  ::BareRuby::String* value_15{};
  std::array<const ::BareRuby::String*, 3> parts_17{};
  void* bytes_18{};
  ::BareRuby::String region_9{};
  value_11 = ::BareRuby::aot::step_2(self_7, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_12));
  if (::BareRuby::Integer::eq(number_8, 1)) {
    return;
  }
  value_13 = number_8;
  text_14 = ::BareRuby::Integer::digit(value_13);
  value_15 = ::BareRuby::aot::step_2(self_7, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_16));
  parts_17 = {value_11, text_14, value_15};
  bytes_18 = __builtin_alloca(::BareRuby::joined_length(parts_17));
  region_9 = ::BareRuby::join(parts_17, bytes_18);
  arg_10 = &region_9;
  ::BareRuby::Object::show(arg_10);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_19{&main_object};
    int32_t a_20{};
    ::BareRuby::Nilable<int32_t> b_21{};
    ::BareRuby::String* arg_26{};
    int32_t value_28{};
    ::BareRuby::String* text_29{};
    int32_t value_30{};
    ::BareRuby::String* text_31{};
    int32_t value_33{};
    ::BareRuby::String* text_34{};
    std::array<const ::BareRuby::String*, 6> parts_36{};
    void* bytes_37{};
    ::BareRuby::String* arg_38{};
    ::BareRuby::String* value_39{};
    ::BareRuby::String* value_42{};
    ::BareRuby::String* value_43{};
    int32_t value_45{};
    ::BareRuby::String* text_46{};
    ::BareRuby::String region_47{};
    std::array<const ::BareRuby::String*, 2> parts_48{};
    void* bytes_49{};
    std::array<const ::BareRuby::String*, 3> parts_50{};
    void* bytes_51{};
    ::BareRuby::String* arg_52{};
    ::BareRuby::Nilable<int32_t> value_54{};
    ::BareRuby::String* text_55{};
    ::BareRuby::String* text_56{};
    ::BareRuby::String* value_57{};
    std::array<const ::BareRuby::String*, 5> parts_60{};
    void* bytes_61{};
    ::BareRuby::String* value_62{};
    ::BareRuby::String region_22{};
    ::BareRuby::String region_23{};
    ::BareRuby::String region_24{};
    ::BareRuby::String region_25{};
    a_20 = 1;
    value_28 = a_20;
    text_29 = ::BareRuby::Integer::digit(value_28);
    a_20 = 2;
    value_30 = a_20;
    text_31 = ::BareRuby::Integer::digit(value_30);
    value_33 = a_20;
    text_34 = ::BareRuby::Integer::digit(value_33);
    parts_36 = {&::BareRuby::aot::string_27, text_29, text_31, &::BareRuby::aot::string_32, text_34, &::BareRuby::aot::string_35};
    bytes_37 = __builtin_alloca(::BareRuby::joined_length(parts_36));
    region_22 = ::BareRuby::join(parts_36, bytes_37);
    arg_26 = &region_22;
    ::BareRuby::Object::show(arg_26);
    value_39 = ::BareRuby::aot::step_2(self_19, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_40));
    value_43 = ::BareRuby::aot::step_2(self_19, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_44));
    value_45 = a_20;
    text_46 = ::BareRuby::Integer::digit(value_45);
    parts_48 = {value_43, text_46};
    bytes_49 = __builtin_alloca(::BareRuby::joined_length(parts_48));
    region_47 = ::BareRuby::join(parts_48, bytes_49);
    value_42 = &region_47;
    parts_50 = {value_39, &::BareRuby::aot::string_41, value_42};
    bytes_51 = __builtin_alloca(::BareRuby::joined_length(parts_50));
    region_23 = ::BareRuby::join(parts_50, bytes_51);
    arg_38 = &region_23;
    ::BareRuby::Object::show(arg_38);
    ::BareRuby::aot::leave_3(self_19, 1);
    ::BareRuby::aot::leave_3(self_19, 2);
    b_21 = ::BareRuby::Nilable<int32_t>{};
    if (::BareRuby::Integer::eq(a_20, 1)) {
      b_21 = ::BareRuby::Nilable<int32_t>{true, 3};
    }
    value_54 = b_21;
    text_55 = (value_54.present ? ::BareRuby::Integer::digit(value_54.value) : ::BareRuby::aot::to_s_1());
    text_56 = ::BareRuby::aot::to_s_1();
    value_57 = const_cast<::BareRuby::String*>(&::BareRuby::aot::string_58);
    parts_60 = {&::BareRuby::aot::string_53, text_55, text_56, value_57, &::BareRuby::aot::string_59};
    bytes_61 = __builtin_alloca(::BareRuby::joined_length(parts_60));
    region_24 = ::BareRuby::join(parts_60, bytes_61);
    arg_52 = &region_24;
    ::BareRuby::Object::show(arg_52);
    value_62 = ::BareRuby::aot::step_2(self_19, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_63));
  }
}
