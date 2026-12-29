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
  ::BareRuby::moving::Frame frame_20{{}, {}};
  value_16 = n_13;
  text_17 = ::BareRuby::Integer::digit(value_16);
  parts_18 = {&::BareRuby::aot::string_15, text_17};
  if (contents_19.small(::BareRuby::joined_length(parts_18))) contents_19.start = __builtin_alloca(contents_19.grow());
  *region_12 = ::BareRuby::join(parts_18, contents_19.start);
  value_14 = region_12;
  ::BareRuby::moving::leave({contents_19}, value_14, region_12);
  return value_14;
}
void show_name_5(::BareRuby::aot::Object* self_21, int32_t n_22) {
  ::BareRuby::moving::Room contents_26{};
  ::BareRuby::String* arg_24{};
  ::BareRuby::String* received_25{};
  ::BareRuby::String region_23{};
  received_25 = ::BareRuby::aot::name_4(self_21, &region_23, n_22);
  if (contents_26.small()) contents_26.start = __builtin_alloca(contents_26.grow());
  ::BareRuby::moving::receive(contents_26, received_25);
  arg_24 = received_25;
  ::BareRuby::Object::show(arg_24);
}
[[noreturn]] void raise_name_6(::BareRuby::aot::Object* self_27, int32_t n_28) {
  ::BareRuby::moving::Room contents_33{};
  ::BareRuby::String* arg_31{};
  ::BareRuby::String* received_32{};
  const std::size_t top_34 = ::BareRuby::exception_top;
  ::BareRuby::aot::ReadError_1* region_29 = ::BareRuby::allocate_exception<::BareRuby::aot::ReadError_1>();
  ::BareRuby::String* region_30 = ::BareRuby::allocate_exception<::BareRuby::String>();
  received_32 = ::BareRuby::aot::name_4(self_27, region_30, n_28);
  if (contents_33.small(::BareRuby::moving::received_size(top_34, false))) contents_33.start = __builtin_alloca(contents_33.grow());
  ::BareRuby::moving::receive_all(contents_33, top_34, false, received_32);
  arg_31 = received_32;
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_3(region_29, arg_31);
  throw region_29;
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
      ::BareRuby::aot::Object* self_35{&main_object};
      {
        const std::size_t top_38 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::show_name_5(self_35, 4);
          ::BareRuby::aot::raise_name_6(self_35, 5);
        } catch (::BareRuby::aot::ReadError_1* e_36) {
          ::BareRuby::Handling handling_37{e_36};
          ::BareRuby::Object::show(::BareRuby::aot::text_2(e_36));
          ::BareRuby::exception_top = top_38;
        }
      }
    }
  } catch (...) {
    std::terminate();
  }
}
