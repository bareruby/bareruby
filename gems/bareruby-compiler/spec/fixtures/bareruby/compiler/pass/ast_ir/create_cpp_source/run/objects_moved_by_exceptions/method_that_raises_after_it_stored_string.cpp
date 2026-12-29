#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "string.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_42{"w", 1};
const ::BareRuby::String string_55{"f", 1};
const ::BareRuby::String string_60{"x", 1};
const ::BareRuby::String string_71{"", 0};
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
  ::BareRuby::String* arg_23{};
  ::BareRuby::aot::Node_3* arg_24{};
  arg_23 = forwarded_21;
  arg_24 = forwarded_22;
  *region_20 = ::BareRuby::aot::Node_3{};
  ::BareRuby::aot::initialize_9(region_20, arg_23, arg_24);
  return region_20;
}
::BareRuby::String* initialize_8(::BareRuby::aot::RuntimeError_1* self_25, ::BareRuby::String* message_26) {
  return (self_25->message = message_26);
}
::BareRuby::aot::Node_3* initialize_9(::BareRuby::aot::Node_3* self_27, ::BareRuby::String* value_28, ::BareRuby::aot::Node_3* rest_29) {
  self_27->value = value_28;
  ::BareRuby::moving::hold(self_27);
  return ((::BareRuby::moving::hold(self_27), self_27->rest = rest_29));
}
::BareRuby::String* name_10(::BareRuby::aot::Holder_2* self_30) {
  return self_30->name;
}
::BareRuby::String* name_set_11(::BareRuby::aot::Holder_2* self_31, ::BareRuby::String* forwarded_32) {
  return ((::BareRuby::moving::hold(self_31), self_31->name = forwarded_32));
}
::BareRuby::aot::Node_3* overwrite_12(::BareRuby::aot::Object* self_33, int32_t n_34) {
  ::BareRuby::moving::Room region_39{};
  ::BareRuby::moving::Room contents_40{};
  ::BareRuby::aot::Node_3* value_35{};
  ::BareRuby::aot::Node_3 region_36{};
  ::BareRuby::aot::Node_3* value_38{};
  ::BareRuby::String* arg_41{};
  int32_t value_43{};
  ::BareRuby::String* text_44{};
  std::array<const ::BareRuby::String*, 2> parts_45{};
  ::BareRuby::aot::Node_3* arg_46{};
  ::BareRuby::aot::Node_3* received_47{};
  ::BareRuby::moving::Frame frame_48{{&region_36}, {&region_39}};
  ::BareRuby::String region_37{};
  if (::BareRuby::Integer::same(n_34, 0)) {
    value_38 = nullptr;
    ::BareRuby::moving::leave({&region_36, &region_37, region_39, contents_40}, value_38);
    return value_38;
  }
  value_43 = ::BareRuby::Integer::minus(n_34, 1);
  text_44 = ::BareRuby::Integer::digit(value_43);
  parts_45 = {&::BareRuby::aot::string_42, text_44};
  if (contents_40.small(::BareRuby::joined_length(parts_45))) contents_40.start = __builtin_alloca(contents_40.grow());
  region_37 = ::BareRuby::join(parts_45, contents_40.start);
  arg_41 = &region_37;
  received_47 = ::BareRuby::aot::overwrite_12(self_33, ::BareRuby::Integer::minus(n_34, 1));
  if (region_39.small()) region_39.start = __builtin_alloca(region_39.grow());
  ::BareRuby::moving::receive(region_39, received_47);
  arg_46 = received_47;
  value_35 = ::BareRuby::aot::new_7(&region_36, arg_41, arg_46);
  ::BareRuby::moving::leave({&region_36, &region_37, region_39, contents_40}, value_35);
  return value_35;
}
[[noreturn]] void set_13(::BareRuby::aot::Object* self_49, ::BareRuby::String* region_50, ::BareRuby::aot::Holder_2* holder_51, int32_t n_52) {
  ::BareRuby::moving::Room contents_59{};
  ::BareRuby::aot::Holder_2* arg_53{};
  ::BareRuby::String* arg_54{};
  int32_t value_56{};
  ::BareRuby::String* text_57{};
  std::array<const ::BareRuby::String*, 2> parts_58{};
  ::BareRuby::moving::Frame frame_61{{}, {}};
  try {
    arg_53 = holder_51;
    value_56 = n_52;
    text_57 = ::BareRuby::Integer::digit(value_56);
    parts_58 = {&::BareRuby::aot::string_55, text_57};
    if (contents_59.small(::BareRuby::joined_length(parts_58))) contents_59.start = __builtin_alloca(contents_59.grow());
    *region_50 = ::BareRuby::join(parts_58, contents_59.start);
    arg_54 = region_50;
    ::BareRuby::aot::name_set_11(arg_53, arg_54);
    ::BareRuby::aot::raise_5(self_49, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_60));
  } catch (...) {
    ::BareRuby::moving::leave({contents_59}, region_50, ::BareRuby::moving::Raised{::BareRuby::aot::visit_raised_14});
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
      ::BareRuby::moving::Room contents_66{};
      ::BareRuby::moving::Room region_69{};
      ::BareRuby::aot::Object* self_62{&main_object};
      ::BareRuby::aot::Holder_2* holder_63{};
      ::BareRuby::String* left_72{};
      ::BareRuby::aot::Holder_2 region_64{};
      ::BareRuby::String region_65{};
      holder_63 = ::BareRuby::aot::new_6(&region_64);
      {
        const std::size_t top_70 = ::BareRuby::exception_top;
        try {
          try {
            ::BareRuby::aot::set_13(self_62, &region_65, holder_63, 3);
          } catch (...) {
            if (contents_66.small()) contents_66.start = __builtin_alloca(contents_66.grow());
            ::BareRuby::moving::receive(contents_66, ::BareRuby::moving::Raised{::BareRuby::aot::visit_raised_14});
            throw;
          }
          if (contents_66.small()) contents_66.start = __builtin_alloca(contents_66.grow());
          ::BareRuby::moving::receive(contents_66);
        } catch (::BareRuby::aot::RuntimeError_1* exception_67) {
          ::BareRuby::Handling handling_68{exception_67};
          ::BareRuby::aot::overwrite_12(self_62, 9);
          if (region_69.small()) region_69.start = __builtin_alloca(region_69.grow());
          ::BareRuby::moving::receive(region_69);
          ::BareRuby::exception_top = top_70;
        }
      }
      ::BareRuby::Object::show(((left_72 = ::BareRuby::aot::name_10(holder_63)) != nullptr ? left_72 : const_cast<::BareRuby::String*>(&::BareRuby::aot::string_71)));
    }
  } catch (...) {
    std::terminate();
  }
}
