#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "string.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_40{"w", 1};
const ::BareRuby::String string_52{"f", 1};
const ::BareRuby::String string_57{"x", 1};
const ::BareRuby::String string_68{"", 0};
}

namespace BareRuby::aot {
struct RuntimeError_1;
struct Holder_2;
struct Node_3;
struct Object {};
struct RuntimeError_1 : ::BareRuby::moving::Movable {
  ::BareRuby::String* message{};
};
struct Holder_2 : ::BareRuby::moving::Movable {
  ::BareRuby::String* name{};
};
struct Node_3 : ::BareRuby::moving::Movable {
  ::BareRuby::String* value{};
  ::BareRuby::aot::Node_3* rest{};
};
void visit_references(RuntimeError_1& object) {
  ::BareRuby::moving::visit(object.message);
}
void visit_references(Holder_2& object) {
  ::BareRuby::moving::visit(object.name);
}
void visit_references(Node_3& object) {
  ::BareRuby::moving::visit(object.value);
  ::BareRuby::moving::visit(object.rest);
}
void visit_raised_14() {
  try {
    throw;
  } catch (::BareRuby::aot::RuntimeError_1* exception) {
    ::BareRuby::moving::visit_exception(exception);
  } catch (...) {}
}
void initialize_4(::BareRuby::aot::Holder_2*);
[[noreturn]] void raise_5(::BareRuby::aot::Object*, ::BareRuby::String*);
::BareRuby::aot::Holder_2* new_6(::BareRuby::aot::Holder_2*);
::BareRuby::aot::Node_3* new_7(::BareRuby::aot::Node_3*, ::BareRuby::String*, ::BareRuby::aot::Node_3*);
::BareRuby::String* initialize_8(::BareRuby::aot::RuntimeError_1*, ::BareRuby::String*);
::BareRuby::aot::Node_3* initialize_9(::BareRuby::aot::Node_3*, ::BareRuby::String*, ::BareRuby::aot::Node_3*);
::BareRuby::String* name_10(::BareRuby::aot::Holder_2*);
::BareRuby::String* name_set_11(::BareRuby::aot::Holder_2*, ::BareRuby::String*);
::BareRuby::aot::Node_3* overwrite_12(::BareRuby::aot::Object*, int32_t);
[[noreturn]] void set_13(::BareRuby::aot::Object*, ::BareRuby::String*, ::BareRuby::aot::Holder_2*, int32_t);
void initialize_4(::BareRuby::aot::Holder_2* self_15) {
}
[[noreturn]] void raise_5(::BareRuby::aot::Object* self_16, ::BareRuby::String* forwarded_17) {
  ::BareRuby::aot::RuntimeError_1* region_18 = ::BareRuby::allocate_exception<::BareRuby::aot::RuntimeError_1>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_8(region_18, forwarded_17);
  throw region_18;
}
::BareRuby::aot::Holder_2* new_6(::BareRuby::aot::Holder_2* region_19) {
  *region_19 = ::BareRuby::aot::Holder_2{};
  ::BareRuby::aot::initialize_4(region_19);
  return region_19;
}
::BareRuby::aot::Node_3* new_7(::BareRuby::aot::Node_3* region_20, ::BareRuby::String* forwarded_21, ::BareRuby::aot::Node_3* forwarded_22) {
  *region_20 = ::BareRuby::aot::Node_3{};
  ::BareRuby::aot::initialize_9(region_20, forwarded_21, forwarded_22);
  return region_20;
}
::BareRuby::String* initialize_8(::BareRuby::aot::RuntimeError_1* self_23, ::BareRuby::String* message_24) {
  return (self_23->message = message_24);
}
::BareRuby::aot::Node_3* initialize_9(::BareRuby::aot::Node_3* self_25, ::BareRuby::String* value_26, ::BareRuby::aot::Node_3* rest_27) {
  self_25->value = value_26;
  ::BareRuby::moving::hold(self_25);
  return ((::BareRuby::moving::hold(self_25), self_25->rest = rest_27));
}
::BareRuby::String* name_10(::BareRuby::aot::Holder_2* self_28) {
  return self_28->name;
}
::BareRuby::String* name_set_11(::BareRuby::aot::Holder_2* self_29, ::BareRuby::String* forwarded_30) {
  return ((::BareRuby::moving::hold(self_29), self_29->name = forwarded_30));
}
::BareRuby::aot::Node_3* overwrite_12(::BareRuby::aot::Object* self_31, int32_t n_32) {
  ::BareRuby::moving::Room region_37{};
  ::BareRuby::moving::Room contents_38{};
  ::BareRuby::aot::Node_3* value_33{};
  ::BareRuby::aot::Node_3 region_34{};
  ::BareRuby::aot::Node_3* value_36{};
  ::BareRuby::String* arg_39{};
  int32_t value_41{};
  ::BareRuby::String* text_42{};
  std::array<const ::BareRuby::String*, 2> parts_43{};
  ::BareRuby::aot::Node_3* arg_44{};
  ::BareRuby::aot::Node_3* received_45{};
  ::BareRuby::moving::Frame frame_46{&region_34, &region_37};
  ::BareRuby::String region_35{};
  if (::BareRuby::Integer::same(n_32, 0)) {
    value_36 = nullptr;
    ::BareRuby::moving::leave({&region_34, &region_35, region_37, contents_38}, value_36);
    return value_36;
  }
  value_41 = ::BareRuby::Integer::minus(n_32, 1);
  text_42 = ::BareRuby::Integer::digit(value_41);
  parts_43 = {&::BareRuby::aot::string_40, text_42};
  if (contents_38.small(::BareRuby::joined_length(parts_43))) contents_38.start = __builtin_alloca(contents_38.grow());
  region_35 = ::BareRuby::join(parts_43, contents_38.start);
  arg_39 = &region_35;
  received_45 = ::BareRuby::aot::overwrite_12(self_31, ::BareRuby::Integer::minus(n_32, 1));
  if (region_37.small()) region_37.start = __builtin_alloca(region_37.grow());
  ::BareRuby::moving::receive(region_37, received_45);
  arg_44 = received_45;
  value_33 = ::BareRuby::aot::new_7(&region_34, arg_39, arg_44);
  ::BareRuby::moving::leave({&region_34, &region_35, region_37, contents_38}, value_33);
  return value_33;
}
[[noreturn]] void set_13(::BareRuby::aot::Object* self_47, ::BareRuby::String* region_48, ::BareRuby::aot::Holder_2* holder_49, int32_t n_50) {
  ::BareRuby::moving::Room contents_56{};
  ::BareRuby::String* arg_51{};
  int32_t value_53{};
  ::BareRuby::String* text_54{};
  std::array<const ::BareRuby::String*, 2> parts_55{};
  ::BareRuby::moving::Frame frame_58{};
  try {
    value_53 = n_50;
    text_54 = ::BareRuby::Integer::digit(value_53);
    parts_55 = {&::BareRuby::aot::string_52, text_54};
    if (contents_56.small(::BareRuby::joined_length(parts_55))) contents_56.start = __builtin_alloca(contents_56.grow());
    *region_48 = ::BareRuby::join(parts_55, contents_56.start);
    arg_51 = region_48;
    ::BareRuby::aot::name_set_11(holder_49, arg_51);
    ::BareRuby::aot::raise_5(self_47, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_57));
  } catch (...) {
    ::BareRuby::moving::leave({contents_56}, region_48, ::BareRuby::moving::Raised{::BareRuby::aot::visit_raised_14});
    throw;
  }
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Node_3>(); drop<::BareRuby::aot::Holder_2>(); }
void detach_holders() { detach<::BareRuby::aot::Node_3>(); detach<::BareRuby::aot::Holder_2>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::moving::Room contents_63{};
      ::BareRuby::moving::Room region_66{};
      ::BareRuby::aot::Object* self_59{&main_object};
      ::BareRuby::aot::Holder_2* holder_60{};
      ::BareRuby::String* left_69{};
      ::BareRuby::aot::Holder_2 region_61{};
      ::BareRuby::String region_62{};
      holder_60 = ::BareRuby::aot::new_6(&region_61);
      {
        const std::size_t top_67 = ::BareRuby::exception_top;
        try {
          try {
            ::BareRuby::aot::set_13(self_59, &region_62, holder_60, 3);
          } catch (...) {
            if (contents_63.small()) contents_63.start = __builtin_alloca(contents_63.grow());
            ::BareRuby::moving::receive(contents_63, ::BareRuby::moving::Raised{::BareRuby::aot::visit_raised_14});
            throw;
          }
          if (contents_63.small()) contents_63.start = __builtin_alloca(contents_63.grow());
          ::BareRuby::moving::receive(contents_63);
        } catch (::BareRuby::aot::RuntimeError_1* exception_64) {
          ::BareRuby::Handling handling_65{exception_64};
          ::BareRuby::aot::overwrite_12(self_59, 9);
          if (region_66.small()) region_66.start = __builtin_alloca(region_66.grow());
          ::BareRuby::moving::receive(region_66);
          ::BareRuby::exception_top = top_67;
        }
      }
      ::BareRuby::Object::show(((left_69 = ::BareRuby::aot::name_10(holder_60)) != nullptr ? left_69 : const_cast<::BareRuby::String*>(&::BareRuby::aot::string_68)));
    }
  } catch (...) {
    std::terminate();
  }
}
