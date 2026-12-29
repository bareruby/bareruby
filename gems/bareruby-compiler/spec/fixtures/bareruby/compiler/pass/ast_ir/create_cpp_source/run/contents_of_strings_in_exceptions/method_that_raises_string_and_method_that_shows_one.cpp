#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "string.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_15{"m", 1};
}

namespace BareRuby::aot {
struct ReadError_1;
struct Object {};
struct ReadError_1 : ::BareRuby::moving::Movable {
  ::BareRuby::String* text{};
};
void visit_references(ReadError_1& object) {
  ::BareRuby::moving::visit(object.text);
}
void visit_raised_7() {
  try {
    throw;
  } catch (::BareRuby::aot::ReadError_1* exception) {
    ::BareRuby::moving::visit_exception(exception);
  } catch (...) {}
}
::BareRuby::String* text_2(::BareRuby::aot::ReadError_1*);
::BareRuby::String* initialize_3(::BareRuby::aot::ReadError_1*, ::BareRuby::String*);
::BareRuby::String* name_4(::BareRuby::aot::Object*, ::BareRuby::String*, int32_t);
void show_name_5(::BareRuby::aot::Object*, int32_t);
[[noreturn]] void raise_name_6(::BareRuby::aot::Object*, int32_t);
::BareRuby::String* text_2(::BareRuby::aot::ReadError_1* self_8) {
  return self_8->text;
}
::BareRuby::String* initialize_3(::BareRuby::aot::ReadError_1* self_9, ::BareRuby::String* text_10) {
  return ((::BareRuby::moving::hold(self_9), self_9->text = text_10));
}
::BareRuby::String* name_4(::BareRuby::aot::Object* self_11, ::BareRuby::String* region_12, int32_t n_13) {
  ::BareRuby::moving::Room contents_19{};
  ::BareRuby::String* value_14{};
  int32_t value_16{};
  ::BareRuby::String* text_17{};
  std::array<const ::BareRuby::String*, 2> parts_18{};
  value_16 = n_13;
  text_17 = ::BareRuby::Integer::digit(value_16);
  parts_18 = {&::BareRuby::aot::string_15, text_17};
  if (contents_19.small(::BareRuby::joined_length(parts_18))) contents_19.start = __builtin_alloca(contents_19.grow());
  *region_12 = ::BareRuby::join(parts_18, contents_19.start);
  value_14 = region_12;
  ::BareRuby::moving::leave({contents_19}, value_14, region_12);
  return value_14;
}
void show_name_5(::BareRuby::aot::Object* self_20, int32_t n_21) {
  ::BareRuby::moving::Room contents_25{};
  ::BareRuby::String* arg_23{};
  ::BareRuby::String* received_24{};
  ::BareRuby::String region_22{};
  received_24 = ::BareRuby::aot::name_4(self_20, &region_22, n_21);
  if (contents_25.small()) contents_25.start = __builtin_alloca(contents_25.grow());
  ::BareRuby::moving::receive(contents_25, received_24);
  arg_23 = received_24;
  ::BareRuby::Object::show(arg_23);
}
[[noreturn]] void raise_name_6(::BareRuby::aot::Object* self_26, int32_t n_27) {
  ::BareRuby::moving::Room contents_32{};
  ::BareRuby::String* arg_30{};
  ::BareRuby::String* received_31{};
  const std::size_t top_33 = ::BareRuby::exception_top;
  ::BareRuby::aot::ReadError_1* region_28 = ::BareRuby::allocate_exception<::BareRuby::aot::ReadError_1>();
  ::BareRuby::String* region_29 = ::BareRuby::allocate_exception<::BareRuby::String>();
  received_31 = ::BareRuby::aot::name_4(self_26, region_29, n_27);
  if (contents_32.small(::BareRuby::moving::received_size(top_33, false))) contents_32.start = __builtin_alloca(contents_32.grow());
  ::BareRuby::moving::receive_all(contents_32, top_33, false, received_31);
  arg_30 = received_31;
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_3(region_28, arg_30);
  throw region_28;
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::ReadError_1>(); }
void detach_holders() { detach<::BareRuby::aot::ReadError_1>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_34{&main_object};
      {
        const std::size_t top_37 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::show_name_5(self_34, 4);
          ::BareRuby::aot::raise_name_6(self_34, 5);
        } catch (::BareRuby::aot::ReadError_1* e_35) {
          ::BareRuby::Handling handling_36{e_35};
          ::BareRuby::Object::show(::BareRuby::aot::text_2(e_35));
          ::BareRuby::exception_top = top_37;
        }
      }
    }
  } catch (...) {
    std::terminate();
  }
}
