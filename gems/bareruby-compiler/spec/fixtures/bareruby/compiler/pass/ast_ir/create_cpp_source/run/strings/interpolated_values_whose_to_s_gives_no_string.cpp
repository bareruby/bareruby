#include <cstdint>
#include "nilable.hpp"
#include "string.hpp"
#include "symbol_table.hpp"
#include "main.native.hpp"

const ::BareRuby::SymbolName BareRuby::symbol_names[] = {
  {"", 0},
  {"pin", 3},
};

namespace BareRuby::aot {
const ::BareRuby::String string_50{"a", 1};
}

namespace BareRuby::aot {
struct Pin_1;
struct Led_2;
struct Object {};
struct Pin_1 {
  ::BareRuby::String* name{};
};
struct Led_2 {};
void initialize_3(::BareRuby::aot::Led_2*);
::BareRuby::aot::Pin_1* new_4(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
::BareRuby::aot::Pin_1* new_5(::BareRuby::aot::Pin_1*);
::BareRuby::aot::Led_2* new_6(::BareRuby::aot::Led_2*);
void to_s_7(int32_t);
int32_t to_s_8();
::BareRuby::String* initialize_9(::BareRuby::aot::Pin_1*, ::BareRuby::String*);
void initialize_10(::BareRuby::aot::Pin_1*);
::BareRuby::String* to_s_11(::BareRuby::aot::Pin_1*);
uint32_t to_s_12();
float to_s_13(::BareRuby::aot::Led_2*);
void initialize_3(::BareRuby::aot::Led_2* self_14) {
}
::BareRuby::aot::Pin_1* new_4(::BareRuby::aot::Pin_1* region_15, ::BareRuby::String* forwarded_16) {
  *region_15 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_9(region_15, forwarded_16);
  return region_15;
}
::BareRuby::aot::Pin_1* new_5(::BareRuby::aot::Pin_1* region_17) {
  *region_17 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_10(region_17);
  return region_17;
}
::BareRuby::aot::Led_2* new_6(::BareRuby::aot::Led_2* region_18) {
  *region_18 = ::BareRuby::aot::Led_2{};
  ::BareRuby::aot::initialize_3(region_18);
  return region_18;
}
void to_s_7(int32_t self_19) {
}
int32_t to_s_8() {
  return 7;
}
::BareRuby::String* initialize_9(::BareRuby::aot::Pin_1* self_20, ::BareRuby::String* name_21) {
  return (self_20->name = name_21);
}
void initialize_10(::BareRuby::aot::Pin_1* self_22) {
}
::BareRuby::String* to_s_11(::BareRuby::aot::Pin_1* self_23) {
  return self_23->name;
}
uint32_t to_s_12() {
  return 1u;
}
float to_s_13(::BareRuby::aot::Led_2* self_24) {
  return 2.5f;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_25{&main_object};
    ::BareRuby::String* arg_32{};
    int32_t value_33{};
    ::BareRuby::String* text_34{};
    ::BareRuby::NamedText<7> named_35{};
    std::array<const ::BareRuby::String*, 1> parts_36{};
    void* bytes_37{};
    ::BareRuby::String* arg_38{};
    ::BareRuby::String* text_39{};
    ::BareRuby::NamedText<8> named_40{};
    std::array<const ::BareRuby::String*, 1> parts_41{};
    void* bytes_42{};
    ::BareRuby::String* arg_43{};
    ::BareRuby::String* text_44{};
    ::BareRuby::NamedText<5> named_45{};
    std::array<const ::BareRuby::String*, 1> parts_46{};
    void* bytes_47{};
    ::BareRuby::String* arg_48{};
    ::BareRuby::aot::Pin_1* value_49{};
    ::BareRuby::aot::Pin_1 region_51{};
    ::BareRuby::String* text_52{};
    ::BareRuby::NamedText<3> named_53{};
    ::BareRuby::String* given_54{};
    std::array<const ::BareRuby::String*, 1> parts_55{};
    void* bytes_56{};
    ::BareRuby::String* arg_57{};
    ::BareRuby::aot::Pin_1* value_58{};
    ::BareRuby::aot::Pin_1 region_59{};
    ::BareRuby::String* text_60{};
    ::BareRuby::NamedText<3> named_61{};
    ::BareRuby::String* given_62{};
    std::array<const ::BareRuby::String*, 1> parts_63{};
    void* bytes_64{};
    ::BareRuby::String* arg_65{};
    ::BareRuby::aot::Led_2* value_66{};
    ::BareRuby::aot::Led_2 region_67{};
    ::BareRuby::String* text_68{};
    ::BareRuby::NamedText<10> named_69{};
    std::array<const ::BareRuby::String*, 1> parts_70{};
    void* bytes_71{};
    ::BareRuby::String region_26{};
    ::BareRuby::String region_27{};
    ::BareRuby::String region_28{};
    ::BareRuby::String region_29{};
    ::BareRuby::String region_30{};
    ::BareRuby::String region_31{};
    value_33 = 258;
    text_34 = (::BareRuby::aot::to_s_7(value_33), named_35.write("Integer", value_33));
    parts_36 = {text_34};
    bytes_37 = __builtin_alloca(::BareRuby::joined_length(parts_36));
    region_26 = ::BareRuby::join(parts_36, bytes_37);
    arg_32 = &region_26;
    ::BareRuby::Object::show(arg_32);
    text_39 = (::BareRuby::aot::to_s_8(), named_40.write("NilClass", nullptr));
    parts_41 = {text_39};
    bytes_42 = __builtin_alloca(::BareRuby::joined_length(parts_41));
    region_27 = ::BareRuby::join(parts_41, bytes_42);
    arg_38 = &region_27;
    ::BareRuby::Object::show(arg_38);
    text_44 = (::BareRuby::aot::to_s_12(), named_45.write("Class", nullptr));
    parts_46 = {text_44};
    bytes_47 = __builtin_alloca(::BareRuby::joined_length(parts_46));
    region_28 = ::BareRuby::join(parts_46, bytes_47);
    arg_43 = &region_28;
    ::BareRuby::Object::show(arg_43);
    value_49 = ::BareRuby::aot::new_4(&region_51, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_50));
    text_52 = ((given_54 = ::BareRuby::aot::to_s_11(value_49)) != nullptr ? given_54 : named_53.write("Pin", value_49));
    parts_55 = {text_52};
    bytes_56 = __builtin_alloca(::BareRuby::joined_length(parts_55));
    region_29 = ::BareRuby::join(parts_55, bytes_56);
    arg_48 = &region_29;
    ::BareRuby::Object::show(arg_48);
    value_58 = ::BareRuby::aot::new_5(&region_59);
    text_60 = ((given_62 = ::BareRuby::aot::to_s_11(value_58)) != nullptr ? given_62 : named_61.write("Pin", value_58));
    parts_63 = {text_60};
    bytes_64 = __builtin_alloca(::BareRuby::joined_length(parts_63));
    region_30 = ::BareRuby::join(parts_63, bytes_64);
    arg_57 = &region_30;
    ::BareRuby::Object::show_object(arg_57);
    value_66 = ::BareRuby::aot::new_6(&region_67);
    text_68 = (::BareRuby::aot::to_s_13(value_66), named_69.write("Board::Led", value_66));
    parts_70 = {text_68};
    bytes_71 = __builtin_alloca(::BareRuby::joined_length(parts_70));
    region_31 = ::BareRuby::join(parts_70, bytes_71);
    arg_65 = &region_31;
    ::BareRuby::Object::show_object(arg_65);
  }
}
