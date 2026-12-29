#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "proc.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Flag_1;
struct Holder_2;
struct Node_3;
struct Environment_4;
struct Object {};
struct Flag_1 {};
struct Holder_2 : ::BareRuby::moving::Movable {
  ::BareRuby::aot::Node_3* node{};
};
struct Node_3 : ::BareRuby::moving::Movable {
  ::BareRuby::Nilable<int32_t> value{};
  ::BareRuby::aot::Node_3* rest{};
};
struct Environment_4 {
  ::BareRuby::aot::Holder_2* self_16{};
};
void visit_references(Holder_2& object) {
  ::BareRuby::moving::visit(object.node);
}
void visit_references(Node_3& object) {
  ::BareRuby::moving::visit(object.rest);
}
void initialize_5(::BareRuby::aot::Flag_1*);
::BareRuby::aot::Flag_1* new_6(::BareRuby::aot::Flag_1*);
::BareRuby::aot::Holder_2* new_7(::BareRuby::aot::Holder_2*, ::BareRuby::aot::Node_3*);
::BareRuby::aot::Node_3* new_8(::BareRuby::aot::Node_3*, int32_t, ::BareRuby::aot::Node_3*);
::BareRuby::Nilable<int32_t> value_9(::BareRuby::aot::Node_3*);
::BareRuby::aot::Node_3* initialize_10(::BareRuby::aot::Node_3*, int32_t, ::BareRuby::aot::Node_3*);
::BareRuby::aot::Node_3* initialize_11(::BareRuby::aot::Holder_2*, ::BareRuby::aot::Node_3*);
void again_12(::BareRuby::aot::Holder_2*, int32_t, ::BareRuby::Proc);
void print_13(::BareRuby::aot::Holder_2*, int32_t);
::BareRuby::aot::Node_3* build_14(::BareRuby::aot::Object*, int32_t);
void block_15(::BareRuby::aot::Environment_4*, int32_t);
void initialize_5(::BareRuby::aot::Flag_1* self_17) {
}
::BareRuby::aot::Flag_1* new_6(::BareRuby::aot::Flag_1* region_18) {
  *region_18 = ::BareRuby::aot::Flag_1{};
  ::BareRuby::aot::initialize_5(region_18);
  return region_18;
}
::BareRuby::aot::Holder_2* new_7(::BareRuby::aot::Holder_2* region_19, ::BareRuby::aot::Node_3* forwarded_20) {
  *region_19 = ::BareRuby::aot::Holder_2{};
  ::BareRuby::aot::initialize_11(region_19, forwarded_20);
  return region_19;
}
::BareRuby::aot::Node_3* new_8(::BareRuby::aot::Node_3* region_21, int32_t forwarded_22, ::BareRuby::aot::Node_3* forwarded_23) {
  int32_t arg_24{};
  ::BareRuby::aot::Node_3* arg_25{};
  arg_24 = forwarded_22;
  arg_25 = forwarded_23;
  *region_21 = ::BareRuby::aot::Node_3{};
  ::BareRuby::aot::initialize_10(region_21, arg_24, arg_25);
  return region_21;
}
::BareRuby::Nilable<int32_t> value_9(::BareRuby::aot::Node_3* self_26) {
  return self_26->value;
}
::BareRuby::aot::Node_3* initialize_10(::BareRuby::aot::Node_3* self_27, int32_t value_28, ::BareRuby::aot::Node_3* rest_29) {
  self_27->value = ::BareRuby::Nilable<int32_t>{true, value_28};
  return ((::BareRuby::moving::hold(self_27), self_27->rest = rest_29));
}
::BareRuby::aot::Node_3* initialize_11(::BareRuby::aot::Holder_2* self_30, ::BareRuby::aot::Node_3* node_31) {
  return ((::BareRuby::moving::hold(self_30), self_30->node = node_31));
}
void again_12(::BareRuby::aot::Holder_2* self_32, int32_t n_33, ::BareRuby::Proc block_34) {
  ::BareRuby::aot::block_15(static_cast<::BareRuby::aot::Environment_4*>(block_34.environment), n_33);
  if (::BareRuby::Integer::less(1, n_33)) {
    ::BareRuby::aot::again_12(self_32, ::BareRuby::Integer::plus(n_33, -1), block_34);
  }
}
void print_13(::BareRuby::aot::Holder_2* self_35, int32_t n_36) {
  ::BareRuby::aot::Environment_4 region_37{};
  region_37 = ::BareRuby::aot::Environment_4{};
  region_37.self_16 = self_35;
  ::BareRuby::aot::again_12(self_35, n_36, ::BareRuby::Proc{1, &region_37});
}
::BareRuby::aot::Node_3* build_14(::BareRuby::aot::Object* self_38, int32_t count_39) {
  ::BareRuby::moving::Room region_43{};
  ::BareRuby::aot::Node_3* value_40{};
  ::BareRuby::aot::Node_3 region_41{};
  ::BareRuby::aot::Node_3* value_42{};
  int32_t arg_44{};
  ::BareRuby::aot::Node_3* arg_45{};
  ::BareRuby::aot::Node_3* received_46{};
  ::BareRuby::moving::Frame frame_47{{&region_41}, {&region_43}};
  if (::BareRuby::Integer::less(0, count_39)) {
  } else {
    value_42 = nullptr;
    ::BareRuby::moving::leave({&region_41, region_43}, value_42);
    return value_42;
  }
  arg_44 = count_39;
  received_46 = ::BareRuby::aot::build_14(self_38, ::BareRuby::Integer::plus(count_39, -1));
  if (region_43.small()) region_43.start = __builtin_alloca(region_43.grow());
  ::BareRuby::moving::receive(region_43, received_46);
  arg_45 = received_46;
  value_40 = ::BareRuby::aot::new_8(&region_41, arg_44, arg_45);
  ::BareRuby::moving::leave({&region_41, region_43}, value_40);
  return value_40;
}
void block_15(::BareRuby::aot::Environment_4* environment_48, int32_t v_49) {
  ::BareRuby::aot::Node_3* node_50{};
  ::BareRuby::aot::Flag_1* self_51{};
  int32_t w_52{};
  int32_t arg_54{};
  int32_t arg_55{};
  ::BareRuby::Nilable<int32_t> arg_56{};
  {
    ::BareRuby::aot::Flag_1 region_53{};
    self_51 = ::BareRuby::aot::new_6(&region_53);
    {
      w_52 = 5;
      ::BareRuby::Kernel::show((arg_54 = w_52, arg_55 = v_49, ::BareRuby::Integer::plus(arg_54, arg_55)));
    }
  }
  node_50 = environment_48->self_16->node;
  if (node_50 != nullptr) {
    (arg_56 = ::BareRuby::aot::value_9(node_50), (arg_56.present ? static_cast<void>(::BareRuby::Kernel::show(arg_56.value)) : std::terminate()));
  }
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Node_3>(); drop<::BareRuby::aot::Holder_2>(); }
void detach_holders() { detach<::BareRuby::aot::Node_3>(); detach<::BareRuby::aot::Holder_2>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_62{};
    ::BareRuby::aot::Object* self_57{&main_object};
    ::BareRuby::aot::Holder_2* arg_59{};
    ::BareRuby::aot::Node_3* arg_60{};
    ::BareRuby::aot::Node_3* received_61{};
    ::BareRuby::aot::Holder_2 region_58{};
    received_61 = ::BareRuby::aot::build_14(self_57, 2);
    if (region_62.small()) region_62.start = __builtin_alloca(region_62.grow());
    ::BareRuby::moving::receive(region_62, received_61);
    arg_60 = received_61;
    arg_59 = ::BareRuby::aot::new_7(&region_58, arg_60);
    ::BareRuby::aot::print_13(arg_59, 2);
  }
}
