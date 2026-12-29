#include <cstdint>
#include "nilable.hpp"
#include "string.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_15{"fixed", 5};
const ::BareRuby::String string_20{"tag", 3};
const ::BareRuby::String string_25{"q\042\134\000\0121\303\251", 8};
const ::BareRuby::String string_26{"", 0};
const ::BareRuby::String string_27{"back", 4};
const ::BareRuby::String string_28{"none", 4};
const ::BareRuby::String string_30{"none", 4};
const ::BareRuby::String string_32{"none", 4};
const ::BareRuby::String string_33{"kept", 4};
const ::BareRuby::String string_37{"same", 4};
const ::BareRuby::String string_38{"fixed", 5};
const ::BareRuby::String string_39{"fixed", 5};
const ::BareRuby::String string_40{"other", 5};
const ::BareRuby::String string_41{"unused", 6};
const ::BareRuby::String string_42{"last", 4};
}

namespace BareRuby::aot {
struct Memo_1;
struct Object {};
struct Memo_1 {
  ::BareRuby::String* text{};
};
::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1*, ::BareRuby::String*);
::BareRuby::String* initialize_3(::BareRuby::aot::Memo_1*, ::BareRuby::String*);
::BareRuby::String* text_4(::BareRuby::aot::Memo_1*);
::BareRuby::String* fixed_5(::BareRuby::aot::Object*);
::BareRuby::String* pick_6(::BareRuby::aot::Object*, bool);
::BareRuby::String* tag_7(::BareRuby::aot::Object*, int32_t);
::BareRuby::String* tag_8(::BareRuby::aot::Object*, float);
::BareRuby::aot::Memo_1* new_2(::BareRuby::aot::Memo_1* region_9, ::BareRuby::String* forwarded_10) {
  *region_9 = ::BareRuby::aot::Memo_1{};
  ::BareRuby::aot::initialize_3(region_9, forwarded_10);
  return region_9;
}
::BareRuby::String* initialize_3(::BareRuby::aot::Memo_1* self_11, ::BareRuby::String* text_12) {
  return (self_11->text = text_12);
}
::BareRuby::String* text_4(::BareRuby::aot::Memo_1* self_13) {
  return self_13->text;
}
::BareRuby::String* fixed_5(::BareRuby::aot::Object* self_14) {
  return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_15);
}
::BareRuby::String* pick_6(::BareRuby::aot::Object* self_16, bool wanted_17) {
  if (wanted_17) {
    return ::BareRuby::aot::fixed_5(self_16);
  } else {
    return nullptr;
  }
}
::BareRuby::String* tag_7(::BareRuby::aot::Object* self_18, int32_t _value_19) {
  return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_20);
}
::BareRuby::String* tag_8(::BareRuby::aot::Object* self_21, float _value_22) {
  return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_20);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_23{&main_object};
    ::BareRuby::String* left_29{};
    ::BareRuby::String* left_31{};
    ::BareRuby::String* left_34{};
    ::BareRuby::String* arg_35{};
    ::BareRuby::String* arg_36{};
    ::BareRuby::aot::Memo_1 region_24{};
    ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_25));
    ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_26));
    ::BareRuby::Object::show(::BareRuby::Object::echo(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_27)));
    ::BareRuby::Object::show(((left_29 = ::BareRuby::aot::pick_6(self_23, true)) != nullptr ? left_29 : const_cast<::BareRuby::String*>(&::BareRuby::aot::string_28)));
    ::BareRuby::Object::show(((left_31 = ::BareRuby::aot::pick_6(self_23, false)) != nullptr ? left_31 : const_cast<::BareRuby::String*>(&::BareRuby::aot::string_30)));
    ::BareRuby::Object::show(((left_34 = ::BareRuby::aot::text_4(::BareRuby::aot::new_2(&region_24, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_33)))) != nullptr ? left_34 : const_cast<::BareRuby::String*>(&::BareRuby::aot::string_32)));
    if ((arg_35 = ::BareRuby::aot::tag_7(self_23, 1), arg_36 = ::BareRuby::aot::tag_8(self_23, 1.5f), ::BareRuby::Object::same_p(arg_35, arg_36))) {
      ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_37));
    }
    if (::BareRuby::Object::same_p(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_38), const_cast<::BareRuby::String*>(&::BareRuby::aot::string_39))) {
    } else {
      ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_40));
    }
    const_cast<::BareRuby::String*>(&::BareRuby::aot::string_41);
    ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_42));
  }
}
