#include <cstdint>
#include "nilable.hpp"
#include "string.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_5{"", 0};
const ::BareRuby::String string_7{"ab", 2};
}

namespace BareRuby::aot {
struct Object {};
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room contents_9{};
    ::BareRuby::moving::Room contents_10{};
    ::BareRuby::aot::Object* self_1{&main_object};
    ::BareRuby::String* text_2{};
    int32_t i_3{};
    ::BareRuby::String* value_6{};
    std::array<const ::BareRuby::String*, 2> parts_8{};
    ::BareRuby::String region_4{};
    text_2 = const_cast<::BareRuby::String*>(&::BareRuby::aot::string_5);
    i_3 = 0;
    while (::BareRuby::Integer::less(i_3, 3)) {
      value_6 = text_2;
      parts_8 = {value_6, &::BareRuby::aot::string_7};
      if (contents_9.small(::BareRuby::joined_length(parts_8))) contents_9.start = __builtin_alloca(contents_9.grow());
      region_4 = ::BareRuby::join(parts_8, contents_9.start);
      text_2 = &region_4;
      i_3 = ::BareRuby::Integer::plus(i_3, 1);
      ::BareRuby::moving::leave({contents_9, contents_10}, text_2);
      if (contents_10.small()) contents_10.start = __builtin_alloca(contents_10.grow());
      ::BareRuby::moving::receive(contents_10, text_2);
    }
    ::BareRuby::Object::show(text_2);
  }
}
