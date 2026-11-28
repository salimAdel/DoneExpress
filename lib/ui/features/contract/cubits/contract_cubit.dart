import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repositories/metadata_repository.dart';
import '../../../../data/models/contract_model.dart';

class ContractState {
  final StoreContractModel? contract;
  final bool isLoading;
  final String? errorMessage;

  const ContractState({
    this.contract,
    this.isLoading = false,
    this.errorMessage,
  });

  ContractState copyWith({
    StoreContractModel? contract,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ContractState(
      contract: contract ?? this.contract,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ContractCubit extends Cubit<ContractState> {
  final MetadataRepository _metadataRepository;

  ContractCubit({required MetadataRepository metadataRepository})
      : _metadataRepository = metadataRepository,
        super(const ContractState());

  StoreContractModel? get contract => state.contract;
  bool get isLoading => state.isLoading;
  String? get errorMessage => state.errorMessage;

  Future<void> loadContract() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final res = await _metadataRepository.getContract();
      emit(state.copyWith(contract: res, isLoading: false, clearError: true));
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
  }
}

typedef ContractViewModel = ContractCubit;
