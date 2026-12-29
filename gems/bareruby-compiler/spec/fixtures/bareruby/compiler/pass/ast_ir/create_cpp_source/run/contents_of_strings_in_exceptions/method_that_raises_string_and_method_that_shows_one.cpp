#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "string.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_20{"m", 1};
}

namespace BareRuby::aot {
struct ReadError_1;
struct TypeError_2;
struct Object {};
struct ReadError_1 : ::BareRuby::moving::Movable {
  ::BareRuby::String* text{};
};
struct TypeError_2 {};
void visit_references(ReadError_1& object) {
  ::BareRuby::moving::visit(object.text);
}
void visit_raised_10() {
  try {
    throw;
  } catch (::BareRuby::aot::ReadError_1* exception) {
    ::BareRuby::moving::visit_exception(exception);
  } catch (...) {}
}
[[noreturn]] void fail_TypeError_3();
void initialize_4(::BareRuby::aot::TypeError_2*);
::BareRuby::String* text_5(::BareRuby::aot::ReadError_1*);
::BareRuby::String* initialize_6(::BareRuby::aot::ReadError_1*, ::BareRuby::String*);
::BareRuby::String* name_7(::BareRuby::aot::Object*, ::BareRuby::String*, int32_t);
void show_name_8(::BareRuby::aot::Object*, int32_t);
[[noreturn]] void raise_name_9(::BareRuby::aot::Object*, int32_t);
[[noreturn]] void fail_TypeError_3() {
  ::BareRuby::aot::TypeError_2* region_11 = ::BareRuby::allocate_exception<::BareRuby::aot::TypeError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_4(region_11);
  throw region_11;
}
void initialize_4(::BareRuby::aot::TypeError_2* self_12) {
}
::BareRuby::String* text_5(::BareRuby::aot::ReadError_1* self_13) {
  return self_13->text;
}
::BareRuby::String* initialize_6(::BareRuby::aot::ReadError_1* self_14, ::BareRuby::String* text_15) {
  return ((::BareRuby::moving::hold(self_14), self_14->text = text_15));
}
::BareRuby::String* name_7(::BareRuby::aot::Object* self_16, ::BareRuby::String* region_17, int32_t n_18) {
  ::BareRuby::moving::Room contents_24{};
  ::BareRuby::String* value_19{};
  int32_t value_21{};
  ::BareRuby::String* text_22{};
  std::array<const ::BareRuby::String*, 2> parts_23{};
  ::BareRuby::moving::Frame frame_25{{}, {}};
  value_21 = n_18;
  text_22 = ::BareRuby::Integer::digit(value_21);
  parts_23 = {&::BareRuby::aot::string_20, text_22};
  if (contents_24.small(::BareRuby::joined_length(parts_23))) contents_24.start = __builtin_alloca(contents_24.grow());
  *region_17 = ::BareRuby::join(parts_23, contents_24.start);
  value_19 = region_17;
  ::BareRuby::moving::leave({contents_24}, value_19, region_17);
  return value_19;
}
void show_name_8(::BareRuby::aot::Object* self_26, int32_t n_27) {
  ::BareRuby::moving::Room contents_31{};
  ::BareRuby::String* arg_29{};
  ::BareRuby::String* received_30{};
  ::BareRuby::String region_28{};
  received_30 = ::BareRuby::aot::name_7(self_26, &region_28, n_27);
  if (contents_31.small()) contents_31.start = __builtin_alloca(contents_31.grow());
  ::BareRuby::moving::receive(contents_31, received_30);
  arg_29 = received_30;
  ::BareRuby::Object::show(arg_29);
}
[[noreturn]] void raise_name_9(::BareRuby::aot::Object* self_32, int32_t n_33) {
  ::BareRuby::moving::Room contents_38{};
  ::BareRuby::String* arg_36{};
  ::BareRuby::String* received_37{};
  const std::size_t top_39 = ::BareRuby::exception_top;
  ::BareRuby::aot::ReadError_1* region_34 = ::BareRuby::allocate_exception<::BareRuby::aot::ReadError_1>();
  ::BareRuby::String* region_35 = ::BareRuby::allocate_exception<::BareRuby::String>();
  received_37 = ::BareRuby::aot::name_7(self_32, region_35, n_33);
  if (contents_38.small(::BareRuby::moving::received_size(top_39, false))) contents_38.start = __builtin_alloca(contents_38.grow());
  ::BareRuby::moving::receive_all(contents_38, top_39, false, received_37);
  arg_36 = received_37;
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_6(region_34, arg_36);
  throw region_34;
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
      ::BareRuby::aot::Object* self_40{&main_object};
      ::BareRuby::String* arg_43{};
      {
        const std::size_t top_44 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::show_name_8(self_40, 4);
          ::BareRuby::aot::raise_name_9(self_40, 5);
        } catch (::BareRuby::aot::ReadError_1* e_41) {
          ::BareRuby::Handling handling_42{e_41};
          (arg_43 = ::BareRuby::aot::text_5(e_41), (arg_43 != nullptr ? static_cast<void>(::BareRuby::Object::show(arg_43)) : ::BareRuby::aot::fail_TypeError_3()));
          ::BareRuby::exception_top = top_44;
        }
      }
    }
  } catch (...) {
    std::terminate();
  }
}
