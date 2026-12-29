#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct NoMethodError_1;
struct Object {};
struct NoMethodError_1 : ::BareRuby::moving::Movable {
  ::BareRuby::Nilable<int32_t> code{};
  ::BareRuby::aot::NoMethodError_1* older{};
};
::BareRuby::aot::NoMethodError_1* kept_8{};
void visit_references(NoMethodError_1& object) {
  ::BareRuby::moving::visit(object.older);
}
struct Storages_9 : ::BareRuby::moving::Movable {} storages_9{};
void visit_references(Storages_9&) {
  ::BareRuby::moving::visit(kept_8);
}
void visit_raised_10() {
  try {
    throw;
  } catch (::BareRuby::aot::NoMethodError_1* exception) {
    ::BareRuby::moving::visit_exception(exception);
  } catch (...) {}
}
[[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1*);
::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1*);
::BareRuby::aot::NoMethodError_1* older_4(::BareRuby::aot::NoMethodError_1*);
::BareRuby::aot::NoMethodError_1* initialize_5(::BareRuby::aot::NoMethodError_1*);
::BareRuby::Nilable<int32_t> maybe_6(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> try_7(::BareRuby::aot::Object*, ::BareRuby::aot::NoMethodError_1*);
[[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1* region_11) {
  if (::BareRuby::handled != nullptr) std::terminate();
  *region_11 = ::BareRuby::aot::NoMethodError_1{};
  ::BareRuby::aot::initialize_5(region_11);
  throw region_11;
}
::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1* self_12) {
  return self_12->code;
}
::BareRuby::aot::NoMethodError_1* older_4(::BareRuby::aot::NoMethodError_1* self_13) {
  return self_13->older;
}
::BareRuby::aot::NoMethodError_1* initialize_5(::BareRuby::aot::NoMethodError_1* self_14) {
  if (kept_8 != nullptr) {
    self_14->code = ::BareRuby::Nilable<int32_t>{true, 5};
  } else {
    self_14->code = ::BareRuby::Nilable<int32_t>{true, 3};
  }
  self_14->older = kept_8;
  return (kept_8 = self_14);
}
::BareRuby::Nilable<int32_t> maybe_6(::BareRuby::aot::Object* self_15, bool flag_16) {
  if (flag_16) {
    return ::BareRuby::Nilable<int32_t>{true, 3};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
::BareRuby::Nilable<int32_t> try_7(::BareRuby::aot::Object* self_17, ::BareRuby::aot::NoMethodError_1* region_18) {
  ::BareRuby::Nilable<int32_t> arg_19{};
  ::BareRuby::Nilable<int32_t> value_23{};
  {
    const std::size_t top_24 = ::BareRuby::exception_top;
    try {
      return (::BareRuby::Object::show((arg_19 = ::BareRuby::aot::maybe_6(self_17, false), (arg_19.present ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(region_18)), ::BareRuby::Integer::plus(arg_19.value, 1))), ::BareRuby::Nilable<int32_t>{});
    } catch (::BareRuby::aot::NoMethodError_1* raised_22) {
      ::BareRuby::aot::NoMethodError_1* exception_20 = ::BareRuby::moved_exception(raised_22);
      ::BareRuby::Handling handling_21{exception_20};
      value_23 = ::BareRuby::Nilable<int32_t>{true, 0};
      ::BareRuby::exception_top = top_24;
      return value_23;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  ::BareRuby::aot::NoMethodError_1 region_25{};
  ::BareRuby::aot::NoMethodError_1 region_26{};
  ::BareRuby::aot::NoMethodError_1 region_27{};
  try {
    {
      ::BareRuby::moving::Room region_40{};
      ::BareRuby::aot::Object* self_28{&main_object};
      ::BareRuby::aot::NoMethodError_1* kept_29{};
      ::BareRuby::Nilable<int32_t> arg_30{};
      ::BareRuby::Nilable<int32_t> arg_31{};
      ::BareRuby::Nilable<int32_t> left_37{};
      ::BareRuby::Nilable<int32_t> arg_38{};
      ::BareRuby::Object::show((arg_30 = ::BareRuby::aot::maybe_6(self_28, true), (arg_30.present ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(&region_25)), ::BareRuby::Integer::plus(arg_30.value, 1)));
      ::BareRuby::aot::kept_8 = nullptr;
      ::BareRuby::aot::try_7(self_28, &region_26);
      {
        const std::size_t top_35 = ::BareRuby::exception_top;
        try {
          ::BareRuby::Object::show((arg_31 = ::BareRuby::aot::maybe_6(self_28, false), (arg_31.present ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(&region_27)), ::BareRuby::Integer::plus(arg_31.value, 1)));
        } catch (::BareRuby::aot::NoMethodError_1* raised_34) {
          ::BareRuby::aot::NoMethodError_1* exception_32 = ::BareRuby::moved_exception(raised_34);
          ::BareRuby::Handling handling_33{exception_32};
          ::BareRuby::Object::show(1);
          ::BareRuby::exception_top = top_35;
        }
      }
      kept_29 = ::BareRuby::aot::kept_8;
      const std::size_t top_39 = ::BareRuby::exception_top;
      while (kept_29 != nullptr) {
        try {
          ::BareRuby::aot::NoMethodError_1* region_36 = ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_1>();
          ::BareRuby::Object::show(((left_37 = ::BareRuby::aot::code_3(kept_29)).present ? left_37.value : 0));
          kept_29 = ::BareRuby::aot::older_4(kept_29);
          (arg_38 = ::BareRuby::aot::maybe_6(self_28, true), (arg_38.present ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(region_36)), ::BareRuby::Integer::plus(arg_38.value, 1));
          ::BareRuby::moving::leave({region_40, ::BareRuby::moving::raised_after(top_39)}, &::BareRuby::aot::storages_9, kept_29);
          ::BareRuby::exception_top = top_39;
          if (region_40.small()) region_40.start = __builtin_alloca(region_40.grow());
          ::BareRuby::moving::receive(region_40, &::BareRuby::aot::storages_9, kept_29);
        } catch (...) {
          ::BareRuby::moving::leave({region_40, ::BareRuby::moving::raised_after(top_39)}, &::BareRuby::aot::storages_9, kept_29, ::BareRuby::moving::Raised{::BareRuby::aot::visit_raised_10});
          if (region_40.small()) region_40.start = __builtin_alloca(region_40.grow());
          ::BareRuby::moving::receive(region_40, &::BareRuby::aot::storages_9, kept_29, ::BareRuby::moving::Raised{::BareRuby::aot::visit_raised_10});
          throw;
        }
      }
    }
  } catch (...) {
    std::terminate();
  }
}
