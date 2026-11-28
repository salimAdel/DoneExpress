import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repositories/shipping_repository.dart';
import '../../../../data/repositories/metadata_repository.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/models/package_type_model.dart';
import '../../../../data/models/pricing_model.dart';

class CalculatorState {
  final bool isLoading;
  final bool isCalculating;
  final String? errorMessage;
  final AllowedBranchesModel? branches;
  final List<PackageTypeModel> packageTypes;
  final BranchModel? selectedDestination;
  final PackageTypeModel? selectedPackageType;
  final double weight;
  final double codAmount;
  final String paymentMethod;
  final PricingCalculationResult? result;

  const CalculatorState({
    this.isLoading = false,
    this.isCalculating = false,
    this.errorMessage,
    this.branches,
    this.packageTypes = const [],
    this.selectedDestination,
    this.selectedPackageType,
    this.weight = 1.0,
    this.codAmount = 0.0,
    this.paymentMethod = 'prepaid',
    this.result,
  });

  CalculatorState copyWith({
    bool? isLoading,
    bool? isCalculating,
    String? errorMessage,
    bool clearError = false,
    AllowedBranchesModel? branches,
    List<PackageTypeModel>? packageTypes,
    BranchModel? selectedDestination,
    PackageTypeModel? selectedPackageType,
    double? weight,
    double? codAmount,
    String? paymentMethod,
    PricingCalculationResult? result,
  }) {
    return CalculatorState(
      isLoading: isLoading ?? this.isLoading,
      isCalculating: isCalculating ?? this.isCalculating,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      branches: branches ?? this.branches,
      packageTypes: packageTypes ?? this.packageTypes,
      selectedDestination: selectedDestination ?? this.selectedDestination,
      selectedPackageType: selectedPackageType ?? this.selectedPackageType,
      weight: weight ?? this.weight,
      codAmount: codAmount ?? this.codAmount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      result: result ?? this.result,
    );
  }
}

class CalculatorCubit extends Cubit<CalculatorState> {
  final ShippingRepository _shippingRepository;
  final MetadataRepository _metadataRepository;

  CalculatorCubit({
    required ShippingRepository shippingRepository,
    required MetadataRepository metadataRepository,
  })  : _shippingRepository = shippingRepository,
        _metadataRepository = metadataRepository,
        super(const CalculatorState());

  bool get isLoading => state.isLoading;
  bool get isCalculating => state.isCalculating;
  String? get errorMessage => state.errorMessage;
  AllowedBranchesModel? get branches => state.branches;
  List<PackageTypeModel> get packageTypes => state.packageTypes;
  BranchModel? get selectedDestination => state.selectedDestination;
  PackageTypeModel? get selectedPackageType => state.selectedPackageType;
  double get weight => state.weight;
  double get codAmount => state.codAmount;
  String get paymentMethod => state.paymentMethod;
  PricingCalculationResult? get result => state.result;

  Future<void> initialize() async {
    emit(state.copyWith(isLoading: true, clearError: true));

    try {
      final branches = await _metadataRepository.getBranches();
      final packageTypes = await _metadataRepository.getPackageTypes();

      BranchModel? dest;
      if (branches.allowedDestinations.isNotEmpty) {
        dest = branches.allowedDestinations.first;
      }
      PackageTypeModel? type;
      if (packageTypes.isNotEmpty) {
        type = packageTypes.first;
      }

      emit(state.copyWith(
        branches: branches,
        packageTypes: packageTypes,
        selectedDestination: dest,
        selectedPackageType: type,
        isLoading: false,
        clearError: true,
      ));

      await calculate();
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
  }

  void setDestination(BranchModel branch) {
    emit(state.copyWith(selectedDestination: branch));
    calculate();
  }

  void setPackageType(PackageTypeModel type) {
    emit(state.copyWith(selectedPackageType: type));
    calculate();
  }

  void setWeight(double w) {
    emit(state.copyWith(weight: w));
    calculate();
  }

  void setPaymentMethod(String method) {
    emit(state.copyWith(paymentMethod: method));
    calculate();
  }

  void setCodAmount(double amount) {
    emit(state.copyWith(codAmount: amount));
    calculate();
  }

  Future<void> calculate() async {
    if (state.selectedDestination == null) return;

    emit(state.copyWith(isCalculating: true));

    try {
      final res = await _shippingRepository.estimateCost({
        'destination_branch_id': state.selectedDestination!.id,
        'package_type_id': state.selectedPackageType?.id,
        'weight': state.weight,
        'package_value': state.paymentMethod == 'cod' ? state.codAmount : 0.0,
        'shipping_cost_payer': state.paymentMethod == 'cod' ? 'receiver' : 'sender',
      });
      emit(state.copyWith(result: res, isCalculating: false));
    } catch (_) {
      final fallback = PricingCalculationResult(
        basePrice: 49.0,
        extraWeightFee: state.weight > 5 ? (state.weight - 5) * 5 : 0.0,
        totalPrice: 49.0 + (state.weight > 5 ? (state.weight - 5) * 5 : 0.0),
        estimatedDays: 1,
      );
      emit(state.copyWith(result: fallback, isCalculating: false));
    }
  }
}

typedef CalculatorViewModel = CalculatorCubit;
