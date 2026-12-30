#include <cstdint>
#include "nilable.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Environment_1;
struct Environment_2;
struct Object {};
struct Environment_1 {
  ::BareRuby::aot::Object* self_8{};
};
struct Environment_2 {
  ::BareRuby::aot::Object* self_9{};
};
void again_3(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
void again_4(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
void add_5(::BareRuby::aot::Object*, int32_t);
void block_6(::BareRuby::aot::Environment_2*, int32_t);
void block_7(::BareRuby::aot::Environment_1*, int32_t);
void again_3(::BareRuby::aot::Object* self_10, int32_t n_11, ::BareRuby::Proc block_12) {
  ::BareRuby::aot::block_6(static_cast<::BareRuby::aot::Environment_2*>(block_12.environment), n_11);
  if (::BareRuby::Integer::less(1, n_11)) {
    ::BareRuby::aot::again_3(self_10, ::BareRuby::Integer::plus(n_11, -1), block_12);
  }
}
void again_4(::BareRuby::aot::Object* self_13, int32_t n_14, ::BareRuby::Proc block_15) {
  ::BareRuby::aot::block_7(static_cast<::BareRuby::aot::Environment_1*>(block_15.environment), n_14);
  if (::BareRuby::Integer::less(1, n_14)) {
    ::BareRuby::aot::again_4(self_13, ::BareRuby::Integer::plus(n_14, -1), block_15);
  }
}
void add_5(::BareRuby::aot::Object* self_16, int32_t n_17) {
  ::BareRuby::aot::Environment_2 region_18{};
  region_18 = ::BareRuby::aot::Environment_2{};
  region_18.self_9 = self_16;
  ::BareRuby::aot::again_3(self_16, n_17, ::BareRuby::Proc{1, &region_18});
}
void block_6(::BareRuby::aot::Environment_2* environment_19, int32_t v_20) {
  ::BareRuby::aot::Object* self_21{};
  int32_t w_22{};
  int32_t w_23{};
  {
    self_21 = environment_19->self_9;
    {
      w_22 = 1;
      ::BareRuby::Kernel::show(::BareRuby::Integer::plus(w_22, v_20));
    }
    {
      w_23 = 2;
      ::BareRuby::Kernel::show(::BareRuby::Integer::plus(w_23, v_20));
    }
  }
}
void block_7(::BareRuby::aot::Environment_1* environment_24, int32_t v_25) {
  ::BareRuby::aot::Object* self_26{};
  int32_t w_27{};
  int32_t w_28{};
  {
    self_26 = environment_24->self_8;
    {
      w_27 = 1;
      ::BareRuby::Kernel::show(::BareRuby::Integer::plus(w_27, v_25));
    }
    {
      w_28 = 2;
      ::BareRuby::Kernel::show(::BareRuby::Integer::plus(w_28, v_25));
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_29{&main_object};
    ::BareRuby::aot::Environment_1 region_30{};
    region_30 = ::BareRuby::aot::Environment_1{};
    region_30.self_8 = self_29;
    ::BareRuby::aot::add_5(self_29, 2);
    ::BareRuby::aot::again_4(self_29, 1, ::BareRuby::Proc{2, &region_30});
  }
}
