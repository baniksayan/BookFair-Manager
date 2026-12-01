import '../database/database_exceptions.dart';
import '../../features/book_fairs/domain/entities/partner.dart';

/// User roles in the BookFair Manager multi-partner business hierarchy.
enum AppUserRole {
  /// Fair owner / primary organizer with full administrative authority.
  owner,

  /// Full equity business partner with financial and operational authority.
  partner,

  /// Financial investor with view and profit-sharing rights, but limited operational rights.
  investor,

  /// Stall volunteer or counter cashier with checkout and book lookup access only.
  seller;

  /// Whether this role has managerial authority to override out-of-stock titles at checkout.
  bool get canOverrideStock =>
      this == AppUserRole.owner || this == AppUserRole.partner;

  /// Whether this role has authority to modify purchase batches and acquisition costs.
  bool get canModifyAcquisitionCost =>
      this == AppUserRole.owner || this == AppUserRole.partner;

  /// Whether this role has authority to disburse cashbook refunds for returns.
  bool get canProcessRefunds =>
      this == AppUserRole.owner || this == AppUserRole.partner;

  /// Whether this role has authority to create, edit, or cancel operational expenses.
  bool get canManageExpenses =>
      this == AppUserRole.owner || this == AppUserRole.partner;

  /// Whether this role has authority to modify partner equity or capital investments.
  bool get canManageInvestments =>
      this == AppUserRole.owner || this == AppUserRole.partner;

  /// Whether this role has authority to perform administrative financial operations
  /// (e.g. write-offs, account reconciliation, baseline cutovers).
  bool get canAccessAdminOperations =>
      this == AppUserRole.owner || this == AppUserRole.partner;

  /// Maps an entity [PartnerRole] to an [AppUserRole].
  static AppUserRole fromPartnerRole(PartnerRole partnerRole) {
    switch (partnerRole) {
      case PartnerRole.owner:
        return AppUserRole.owner;
      case PartnerRole.investor:
        return AppUserRole.investor;
      case PartnerRole.partner:
        return AppUserRole.partner;
    }
  }
}

/// Business-layer authorization guard ensuring that unauthorized sellers and volunteers
/// cannot perform managerial, financial, costing, or equity operations.
abstract final class BusinessAuthorizationService {
  /// Enforces that the actor has permission to override negative stock at POS checkout.
  static void verifyCanOverrideStock({required AppUserRole role}) {
    if (!role.canOverrideStock) {
      throw const UnauthorizedException(
        'Unauthorized: Ordinary sellers and volunteers cannot authorize negative stock overrides. An active manager or partner is required.',
      );
    }
  }

  /// Enforces that the actor has permission to create or revise purchase batches and acquisition costs.
  static void verifyCanModifyAcquisitionCost({required AppUserRole role}) {
    if (!role.canModifyAcquisitionCost) {
      throw const UnauthorizedException(
        'Unauthorized: Ordinary sellers cannot create procurement batches or modify book acquisition costs. Managerial authority required.',
      );
    }
  }

  /// Enforces that the actor has permission to disburse refunds from business cashbook accounts.
  static void verifyCanProcessRefunds({required AppUserRole role}) {
    if (!role.canProcessRefunds) {
      throw const UnauthorizedException(
        'Unauthorized: Ordinary sellers cannot issue customer refunds or debit business cashbook accounts. Managerial authority required.',
      );
    }
  }

  /// Enforces that the actor has permission to create, update, or cancel operational expenses.
  static void verifyCanManageExpenses({required AppUserRole role}) {
    if (!role.canManageExpenses) {
      throw const UnauthorizedException(
        'Unauthorized: Ordinary sellers cannot create, edit, or cancel operational expenses. Managerial authority required.',
      );
    }
  }

  /// Enforces that the actor has permission to record or alter partner capital investments.
  static void verifyCanManageInvestments({required AppUserRole role}) {
    if (!role.canManageInvestments) {
      throw const UnauthorizedException(
        'Unauthorized: Ordinary sellers cannot create or modify partner equity and investments. Owner or partner authority required.',
      );
    }
  }

  /// Enforces that the actor has permission to execute administrative financial operations.
  static void verifyCanAccessAdminOperations({required AppUserRole role}) {
    if (!role.canAccessAdminOperations) {
      throw const UnauthorizedException(
        'Unauthorized: Ordinary sellers cannot execute administrative financial operations or journal modifications. Managerial authority required.',
      );
    }
  }
}
