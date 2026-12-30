#include <cstdint>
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
  int32_t value{};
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
int32_t value_9(::BareRuby::aot::Node_3*);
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
  *region_21 = ::BareRuby::aot::Node_3{};
  ::BareRuby::aot::initialize_10(region_21, forwarded_22, forwarded_23);
  return region_21;
}
int32_t value_9(::BareRuby::aot::Node_3* self_24) {
  return self_24->value;
}
::BareRuby::aot::Node_3* initialize_10(::BareRuby::aot::Node_3* self_25, int32_t value_26, ::BareRuby::aot::Node_3* rest_27) {
  self_25->value = value_26;
  return ((::BareRuby::moving::hold(self_25), self_25->rest = rest_27));
}
::BareRuby::aot::Node_3* initialize_11(::BareRuby::aot::Holder_2* self_28, ::BareRuby::aot::Node_3* node_29) {
  return ((::BareRuby::moving::hold(self_28), self_28->node = node_29));
}
void again_12(::BareRuby::aot::Holder_2* self_30, int32_t n_31, ::BareRuby::Proc block_32) {
  ::BareRuby::aot::block_15(static_cast<::BareRuby::aot::Environment_4*>(block_32.environment), n_31);
  if (::BareRuby::Integer::less(1, n_31)) {
    ::BareRuby::aot::again_12(self_30, ::BareRuby::Integer::plus(n_31, -1), block_32);
  }
}
void print_13(::BareRuby::aot::Holder_2* self_33, int32_t n_34) {
  ::BareRuby::aot::Environment_4 region_35{};
  region_35 = ::BareRuby::aot::Environment_4{};
  region_35.self_16 = self_33;
  ::BareRuby::aot::again_12(self_33, n_34, ::BareRuby::Proc{1, &region_35});
}
::BareRuby::aot::Node_3* build_14(::BareRuby::aot::Object* self_36, int32_t count_37) {
  ::BareRuby::moving::Room region_41{};
  ::BareRuby::aot::Node_3* value_38{};
  ::BareRuby::aot::Node_3 region_39{};
  ::BareRuby::aot::Node_3* value_40{};
  ::BareRuby::aot::Node_3* arg_42{};
  ::BareRuby::aot::Node_3* received_43{};
  ::BareRuby::moving::Frame frame_44{&region_39, &region_41};
  if (::BareRuby::Integer::less(0, count_37)) {
  } else {
    value_40 = nullptr;
    ::BareRuby::moving::leave({&region_39, region_41}, value_40);
    return value_40;
  }
  received_43 = ::BareRuby::aot::build_14(self_36, ::BareRuby::Integer::plus(count_37, -1));
  if (region_41.small()) region_41.start = __builtin_alloca(region_41.grow());
  ::BareRuby::moving::receive(region_41, received_43);
  arg_42 = received_43;
  value_38 = ::BareRuby::aot::new_8(&region_39, count_37, arg_42);
  ::BareRuby::moving::leave({&region_39, region_41}, value_38);
  return value_38;
}
void block_15(::BareRuby::aot::Environment_4* environment_45, int32_t v_46) {
  ::BareRuby::aot::Node_3* node_47{};
  ::BareRuby::aot::Flag_1* self_48{};
  int32_t w_49{};
  {
    ::BareRuby::aot::Flag_1 region_50{};
    self_48 = ::BareRuby::aot::new_6(&region_50);
    {
      w_49 = 5;
      ::BareRuby::Kernel::show(::BareRuby::Integer::plus(w_49, v_46));
    }
  }
  node_47 = environment_45->self_16->node;
  if (node_47 != nullptr) {
    ::BareRuby::Kernel::show(::BareRuby::aot::value_9(node_47));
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
    ::BareRuby::moving::Room region_56{};
    ::BareRuby::aot::Object* self_51{&main_object};
    ::BareRuby::aot::Holder_2* arg_53{};
    ::BareRuby::aot::Node_3* arg_54{};
    ::BareRuby::aot::Node_3* received_55{};
    ::BareRuby::aot::Holder_2 region_52{};
    received_55 = ::BareRuby::aot::build_14(self_51, 2);
    if (region_56.small()) region_56.start = __builtin_alloca(region_56.grow());
    ::BareRuby::moving::receive(region_56, received_55);
    arg_54 = received_55;
    arg_53 = ::BareRuby::aot::new_7(&region_52, arg_54);
    ::BareRuby::aot::print_13(arg_53, 2);
  }
}
