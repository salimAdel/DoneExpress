import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repositories/metadata_repository.dart';
import '../../../../data/models/address_model.dart';
import '../../../../data/models/branch_model.dart';
import '../../../../data/models/pickup_point_model.dart';

class AddressesState {
  final List<CustomerAddressModel> addresses;
  final AllowedBranchesModel? branches;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? listErrorMessage;

  const AddressesState({
    this.addresses = const [],
    this.branches,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.listErrorMessage,
  });

  AddressesState copyWith({
    List<CustomerAddressModel>? addresses,
    AllowedBranchesModel? branches,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? listErrorMessage,
    bool clearListError = false,
  }) {
    return AddressesState(
      addresses: addresses ?? this.addresses,
      branches: branches ?? this.branches,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      listErrorMessage: clearListError ? null : (listErrorMessage ?? this.listErrorMessage),
    );
  }
}

class AddressesCubit extends Cubit<AddressesState> {
  final MetadataRepository _metadataRepository;

  AddressesCubit({required MetadataRepository metadataRepository})
      : _metadataRepository = metadataRepository,
        super(const AddressesState());

  List<CustomerAddressModel> get addresses => state.addresses;
  AllowedBranchesModel? get branches => state.branches;
  bool get isLoading => state.isLoading;
  bool get isSubmitting => state.isSubmitting;
  String? get errorMessage => state.errorMessage;
  String? get listErrorMessage => state.listErrorMessage;

  Future<void> loadAddresses() async {
    emit(state.copyWith(isLoading: true, clearError: true, clearListError: true));

    try {
      final list = await _metadataRepository.getAddresses();
      final branches = await _metadataRepository.getBranches();
      emit(state.copyWith(
        addresses: list,
        branches: branches,
        isLoading: false,
        clearError: true,
        clearListError: true,
      ));
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isLoading: false, errorMessage: msg, listErrorMessage: msg));
    }
  }

  Future<List<PickupPointModel>> getPickupPoints(int branchId) async {
    try {
      return await _metadataRepository.getPickupPoints(branchId: branchId);
    } catch (_) {
      return [];
    }
  }

  Future<bool> createAddress({
    required String name,
    required String phone,
    required String street,
    required String city,
    int? branchId,
    int? pickupPointId,
    bool isDefault = false,
  }) async {
    if (state.isSubmitting) return false;
    emit(state.copyWith(isSubmitting: true, clearError: true));

    try {
      final payload = <String, dynamic>{
        'name': name,
        'phone': phone,
        'street': street,
        'city': city,
        'branch_id': branchId,
        'is_default': isDefault,
      };
      if (pickupPointId != null) {
        payload['pickup_point_id'] = pickupPointId;
      }
      final newAddr = await _metadataRepository.createAddress(payload);
      final updated = [newAddr, ...state.addresses];
      emit(state.copyWith(addresses: updated, isSubmitting: false, clearError: true));
      return true;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isSubmitting: false, errorMessage: msg));
      return false;
    }
  }

  Future<bool> deleteAddress(int id) async {
    if (state.isSubmitting) return false;
    emit(state.copyWith(isSubmitting: true, clearError: true));

    try {
      await _metadataRepository.deleteAddress(id);
      final updated = state.addresses.where((a) => a.id != id).toList();
      emit(state.copyWith(addresses: updated, isSubmitting: false, clearError: true));
      return true;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isSubmitting: false, errorMessage: msg));
      return false;
    }
  }
}

typedef AddressesViewModel = AddressesCubit;
