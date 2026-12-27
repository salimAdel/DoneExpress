import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repositories/shipping_repository.dart';
import '../../../../data/repositories/metadata_repository.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/models/pickup_point_model.dart';
import '../../../../data/models/package_type_model.dart';
import '../../../../data/models/pricing_model.dart';
import '../../../../data/models/shipment_model.dart';

class NewShipmentState {
  final int currentStep;
  final bool isLoading;
  final String? errorMessage;

  final AllowedBranchesModel? allowedBranches;
  final List<PickupPointModel> pickupPoints;
  final List<PackageTypeModel> packageTypes;

  final BranchModel? selectedDestination;
  final PickupPointModel? selectedPickupPoint;

  final String receiverName;
  final String receiverPhone;
  final String receiverAddress;

  final PackageTypeModel? selectedPackageType;
  final double weight;
  final int piecesCount;
  final String contentDescription;

  final double packageValue;
  final String paymentMethod;
  final String shippingCostPayer;
  final PricingCalculationResult? pricingQuote;
  final ShipmentModel? createdShipment;
  final List<ShipmentModel> availableConsolidatedShipments;
  final Set<int> selectedConsolidatedIds;
  final bool isLoadingConsolidated;

  const NewShipmentState({
    this.currentStep = 0,
    this.isLoading = false,
    this.errorMessage,
    this.allowedBranches,
    this.pickupPoints = const [],
    this.packageTypes = const [],
    this.selectedDestination,
    this.selectedPickupPoint,
    this.receiverName = '',
    this.receiverPhone = '',
    this.receiverAddress = '',
    this.selectedPackageType,
    this.weight = 1.0,
    this.piecesCount = 1,
    this.contentDescription = '',
    this.packageValue = 0.0,
    this.paymentMethod = 'prepaid',
    this.shippingCostPayer = 'receiver',
    this.pricingQuote,
    this.createdShipment,
    this.availableConsolidatedShipments = const [],
    this.selectedConsolidatedIds = const {},
    this.isLoadingConsolidated = false,
  });

  NewShipmentState copyWith({
    int? currentStep,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    AllowedBranchesModel? allowedBranches,
    List<PickupPointModel>? pickupPoints,
    List<PackageTypeModel>? packageTypes,
    BranchModel? selectedDestination,
    PickupPointModel? selectedPickupPoint,
    bool clearPickupPoint = false,
    String? receiverName,
    String? receiverPhone,
    String? receiverAddress,
    PackageTypeModel? selectedPackageType,
    double? weight,
    int? piecesCount,
    String? contentDescription,
    double? packageValue,
    String? paymentMethod,
    String? shippingCostPayer,
    PricingCalculationResult? pricingQuote,
    bool clearPricingQuote = false,
    ShipmentModel? createdShipment,
    bool clearCreatedShipment = false,
    List<ShipmentModel>? availableConsolidatedShipments,
    Set<int>? selectedConsolidatedIds,
    bool? isLoadingConsolidated,
  }) {
    return NewShipmentState(
      currentStep: currentStep ?? this.currentStep,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      allowedBranches: allowedBranches ?? this.allowedBranches,
      pickupPoints: pickupPoints ?? this.pickupPoints,
      packageTypes: packageTypes ?? this.packageTypes,
      selectedDestination: selectedDestination ?? this.selectedDestination,
      selectedPickupPoint: clearPickupPoint ? null : (selectedPickupPoint ?? this.selectedPickupPoint),
      receiverName: receiverName ?? this.receiverName,
      receiverPhone: receiverPhone ?? this.receiverPhone,
      receiverAddress: receiverAddress ?? this.receiverAddress,
      selectedPackageType: selectedPackageType ?? this.selectedPackageType,
      weight: weight ?? this.weight,
      piecesCount: piecesCount ?? this.piecesCount,
      contentDescription: contentDescription ?? this.contentDescription,
      packageValue: packageValue ?? this.packageValue,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      shippingCostPayer: shippingCostPayer ?? this.shippingCostPayer,
      pricingQuote: clearPricingQuote ? null : (pricingQuote ?? this.pricingQuote),
      createdShipment: clearCreatedShipment ? null : (createdShipment ?? this.createdShipment),
      availableConsolidatedShipments: availableConsolidatedShipments ?? this.availableConsolidatedShipments,
      selectedConsolidatedIds: selectedConsolidatedIds ?? this.selectedConsolidatedIds,
      isLoadingConsolidated: isLoadingConsolidated ?? this.isLoadingConsolidated,
    );
  }
}

class NewShipmentCubit extends Cubit<NewShipmentState> {
  final ShippingRepository _shippingRepository;
  final MetadataRepository _metadataRepository;

  NewShipmentCubit({
    required ShippingRepository shippingRepository,
    required MetadataRepository metadataRepository,
  })  : _shippingRepository = shippingRepository,
        _metadataRepository = metadataRepository,
        super(const NewShipmentState());

  int get currentStep => state.currentStep;
  bool get isLoading => state.isLoading;
  String? get errorMessage => state.errorMessage;
  AllowedBranchesModel? get allowedBranches => state.allowedBranches;
  List<PickupPointModel> get pickupPoints => state.pickupPoints;
  List<PackageTypeModel> get packageTypes => state.packageTypes;
  BranchModel? get selectedDestination => state.selectedDestination;
  PickupPointModel? get selectedPickupPoint => state.selectedPickupPoint;
  String get receiverName => state.receiverName;
  String get receiverPhone => state.receiverPhone;
  String get receiverAddress => state.receiverAddress;
  PackageTypeModel? get selectedPackageType => state.selectedPackageType;
  double get weight => state.weight;
  int get piecesCount => state.piecesCount;
  String get contentDescription => state.contentDescription;
  double get packageValue => state.packageValue;
  String get paymentMethod => state.paymentMethod;
  String get shippingCostPayer => state.shippingCostPayer;
  PricingCalculationResult? get pricingQuote => state.pricingQuote;
  ShipmentModel? get createdShipment => state.createdShipment;

  Future<void> initialize() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final branches = await _metadataRepository.getBranches();
      final types = await _metadataRepository.getPackageTypes();

      BranchModel? dest;
      List<PickupPointModel> points = [];
      PickupPointModel? point;

      if (branches.allowedDestinations.isNotEmpty) {
        dest = branches.allowedDestinations.first;
        points = await _metadataRepository.getPickupPoints(branchId: dest.id);
        if (points.isNotEmpty) {
          point = points.first;
        }
      }

      PackageTypeModel? pkgType = types.isNotEmpty ? types.first : null;

      emit(state.copyWith(
        allowedBranches: branches,
        packageTypes: types,
        selectedDestination: dest,
        pickupPoints: points,
        selectedPickupPoint: point,
        selectedPackageType: pkgType,
        isLoading: false,
        clearError: true,
      ));
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
  }

  Future<void> loadPickupPoints(int branchId) async {
    try {
      final points = await _metadataRepository.getPickupPoints(branchId: branchId);
      emit(state.copyWith(
        pickupPoints: points,
        selectedPickupPoint: points.isNotEmpty ? points.first : null,
        clearPickupPoint: points.isEmpty,
      ));
    } catch (_) {}
  }

  void setDestination(BranchModel branch) {
    emit(state.copyWith(selectedDestination: branch));
    loadPickupPoints(branch.id);
  }

  void setPickupPoint(PickupPointModel point) {
    emit(state.copyWith(selectedPickupPoint: point));
  }

  void setReceiverInfo(String name, String phone, String address) {
    emit(state.copyWith(
      receiverName: name,
      receiverPhone: phone,
      receiverAddress: address,
    ));
  }

  void setPackageSpecs({PackageTypeModel? type, double? weight, int? pieces, String? description}) {
    emit(state.copyWith(
      selectedPackageType: type ?? state.selectedPackageType,
      weight: weight ?? state.weight,
      piecesCount: pieces ?? state.piecesCount,
      contentDescription: description ?? state.contentDescription,
    ));
  }

  void setFinancials({double? val, String? payer, String? paymentMethod}) {
    emit(state.copyWith(
      packageValue: val ?? state.packageValue,
      shippingCostPayer: payer ?? state.shippingCostPayer,
      paymentMethod: paymentMethod ?? state.paymentMethod,
    ));
    calculateQuote();
  }

  Future<void> calculateQuote() async {
    if (state.selectedDestination == null) return;
    try {
      final quote = await _shippingRepository.estimateCost({
        'destination_branch_id': state.selectedDestination!.id,
        if (state.selectedPickupPoint != null) 'pickup_point_id': state.selectedPickupPoint!.id,
        if (state.selectedPackageType != null) 'package_type_id': state.selectedPackageType!.id,
        'weight': state.weight,
        'package_value': state.packageValue,
        'payment_method': state.paymentMethod,
        'shipping_cost_payer': state.shippingCostPayer,
      });
      emit(state.copyWith(pricingQuote: quote));
    } catch (_) {}
  }

  void nextStep() {
    if (state.currentStep < 3) {
      final next = state.currentStep + 1;
      emit(state.copyWith(currentStep: next));
      if (next == 3) {
        calculateQuote();
      }
    }
  }

  void previousStep() {
    if (state.currentStep > 0) {
      emit(state.copyWith(currentStep: state.currentStep - 1));
    }
  }

  Future<void> loadAvailableForConsolidation({int? branchId}) async {
    emit(state.copyWith(isLoadingConsolidated: true));
    try {
      final list = await _shippingRepository.getAvailableForConsolidation(branchId: branchId);
      emit(state.copyWith(
        availableConsolidatedShipments: list,
        isLoadingConsolidated: false,
      ));
    } catch (_) {
      emit(state.copyWith(isLoadingConsolidated: false));
    }
  }

  void toggleConsolidatedShipment(int shipmentId) {
    final updated = Set<int>.from(state.selectedConsolidatedIds);
    if (updated.contains(shipmentId)) {
      updated.remove(shipmentId);
    } else {
      updated.add(shipmentId);
    }
    emit(state.copyWith(selectedConsolidatedIds: updated));
  }

  Future<bool> submitShipment() async {
    if (state.isLoading) return false;

    if (state.selectedDestination == null) {
      emit(state.copyWith(errorMessage: 'يرجى اختيار فرع الوجهة'));
      return false;
    }
    if (state.receiverName.trim().isEmpty) {
      emit(state.copyWith(errorMessage: 'يرجى إدخال اسم المستلم'));
      return false;
    }
    if (state.receiverPhone.trim().isEmpty) {
      emit(state.copyWith(errorMessage: 'يرجى إدخال رقم هاتف المستلم'));
      return false;
    }
    if (state.weight <= 0) {
      emit(state.copyWith(errorMessage: 'وزن الشحنة يجب أن يكون أكبر من الصفر'));
      return false;
    }
    if (state.piecesCount <= 0) {
      emit(state.copyWith(errorMessage: 'عدد القطع يجب أن يكون قطعة واحدة على الأقل'));
      return false;
    }
    if (state.packageValue < 0) {
      emit(state.copyWith(errorMessage: 'قيمة الشحنة لا يمكن أن تكون سالبة'));
      return false;
    }

    emit(state.copyWith(isLoading: true, clearError: true));

    try {
      final isPickup = state.selectedPickupPoint != null;
      final receiverAddr = state.receiverAddress.trim().isNotEmpty
          ? state.receiverAddress.trim()
          : (state.selectedPickupPoint?.address ?? state.selectedDestination?.name ?? 'استلام من الفرع');

      final payload = <String, dynamic>{
        'destination_branch_id': state.selectedDestination!.id,
        if (state.selectedPickupPoint != null) 'pickup_point_id': state.selectedPickupPoint!.id,
        if (state.selectedPackageType != null) 'package_type_id': state.selectedPackageType!.id,
        'delivery_method': isPickup ? 'pickup_point' : 'home_delivery',
        'payment_method': state.paymentMethod,
        'package_value': state.packageValue,
        'shipping_cost_payer': state.shippingCostPayer,
        'weight': state.weight,
        'pieces_count': state.piecesCount,
        'content_description': state.contentDescription.isNotEmpty ? state.contentDescription : 'طرود وشحنات تجارية',
        if (state.selectedConsolidatedIds.isNotEmpty)
          'consolidated_shipment_ids': state.selectedConsolidatedIds.toList(),
        'receiver': {
          'name': state.receiverName.trim(),
          'phone': state.receiverPhone.trim(),
          'address': receiverAddr,
        },
      };

      final shipment = await _shippingRepository.createShipment(payload);
      emit(state.copyWith(
        createdShipment: shipment,
        isLoading: false,
        clearError: true,
      ));
      return true;
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      return false;
    }
  }

  void reset() {
    emit(state.copyWith(
      currentStep: 0,
      clearCreatedShipment: true,
      receiverName: '',
      receiverPhone: '',
      receiverAddress: '',
      packageValue: 0.0,
      paymentMethod: 'prepaid',
      clearPricingQuote: true,
      clearError: true,
    ));
  }
}

typedef NewShipmentViewModel = NewShipmentCubit;
