import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_card.dart';
import 'package:iwapi_beji/components/pengurus_pdf.dart';

/// Shared directory screen with header, search, A-Z sorting, PDF export, and member list.
class PengurusDirectoryView extends StatefulWidget {
  const PengurusDirectoryView({
    super.key,
    required this.badgeIcon,
    required this.badgeLabel,
    required this.subtitle,
    required this.emptyMessage,
    this.trailingActionsBuilder,
  });

  final IconData badgeIcon;
  final String badgeLabel;
  final String subtitle;
  final String emptyMessage;
  final Widget Function(Pengurus pengurus)? trailingActionsBuilder;

  @override
  State<PengurusDirectoryView> createState() => _PengurusDirectoryViewState();
}

class _PengurusDirectoryViewState extends State<PengurusDirectoryView> {
  String _searchQuery = '';
  bool? _sortAscending = true;
  bool? _isExportingPdf = false;
  TextEditingController? _searchController;

  TextEditingController get _resolvedSearchController =>
      _searchController ??= TextEditingController();

  @override
  void dispose() {
    _searchController?.dispose();
    super.dispose();
  }

  Stream<List<Pengurus>> _readPengurus() {
    return FirebaseFirestore.instance.collection('iwapi').snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => Pengurus.fromJson(doc.data()))
              .toList(),
        );
  }

  List<Pengurus> _filterAndSortList(List<Pengurus> list) {
    final q = _searchQuery.trim().toLowerCase();
    final result = q.isEmpty
        ? List<Pengurus>.from(list)
        : list.where((p) {
            return p.nama.toLowerCase().contains(q) ||
                p.jenisUsaha.toLowerCase().contains(q) ||
                p.alamat.toLowerCase().contains(q);
          }).toList();

    final sortAsc = _sortAscending ?? true;
    result.sort((a, b) {
      final nameA = a.nama.trim().toLowerCase();
      final nameB = b.nama.trim().toLowerCase();
      return sortAsc ? nameA.compareTo(nameB) : nameB.compareTo(nameA);
    });
    return result;
  }

  Future<void> _handleExportPdf(List<Pengurus> list) async {
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada data anggota untuk diunduh ke PDF.'),
        ),
      );
      return;
    }

    setState(() => _isExportingPdf = true);
    try {
      await exportPengurusPdf(
        list,
        filterQuery: _searchQuery,
        sortAscending: _sortAscending ?? true,
      );
    } on MissingPluginException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Plugin PDF belum aktif. Hentikan lalu jalankan ulang aplikasi (full restart).',
          ),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuat PDF: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.surfaceBg,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: StreamBuilder<List<Pengurus>>(
              stream: _readPengurus(),
              builder: (context, snapshot) {
                final allPengurus = snapshot.data ?? const <Pengurus>[];
                final filtered = _filterAndSortList(allPengurus);

                return Column(
                  children: [
                    _buildHeader(allPengurus.length),
                    _buildActionToolbar(filtered, allPengurus.length),
                    Expanded(
                      child: _buildBody(snapshot, filtered),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(int totalCount) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primaryBlue, AppTheme.deepBlue],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBlue.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      widget.badgeIcon,
                      color: Colors.white,
                      size: 15,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      widget.badgeLabel,
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$totalCount Anggota',
                  style: GoogleFonts.poppins(
                    color: AppTheme.deepBlue,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Anggota IWAPI Ranting Beji',
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.subtitle,
            style: GoogleFonts.lato(
              fontSize: 13.5,
              color: Colors.white.withValues(alpha: 0.88),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _resolvedSearchController,
            style: GoogleFonts.lato(
              color: AppTheme.textPrimary,
              fontSize: 14.5,
            ),
            onChanged: (value) {
              setState(() => _searchQuery = value);
            },
            decoration: AppTheme.inputDecoration(
              hintText: 'Cari nama, alamat, atau jenis usaha...',
              prefixIcon: Icons.search_rounded,
              fillColor: Colors.white,
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _resolvedSearchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppTheme.textSecondary,
                        size: 20,
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionToolbar(List<Pengurus> visibleList, int totalCount) {
    final isFiltering = _searchQuery.trim().isNotEmpty;
    final sortAsc = _sortAscending ?? true;
    final isExporting = _isExportingPdf ?? false;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      child: Row(
        children: [
          _ToolbarButton(
            icon: Icons.sort_by_alpha_rounded,
            label: sortAsc ? 'Urutkan: A–Z' : 'Urutkan: Z–A',
            tooltip: sortAsc ? 'Ubah urutan Z–A' : 'Ubah urutan A–Z',
            onTap: () {
              setState(() => _sortAscending = !sortAsc);
            },
          ),
          if (isFiltering) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${visibleList.length} dari $totalCount',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.lato(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          ] else
            const Spacer(),
          _ToolbarButton(
            icon: Icons.picture_as_pdf_outlined,
            label: isExporting ? 'Menyiapkan...' : 'Unduh PDF',
            tooltip: 'Download data anggota dalam format PDF',
            accentColor: const Color(0xFFDC2626),
            isLoading: isExporting,
            onTap: isExporting ? null : () => _handleExportPdf(visibleList),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    AsyncSnapshot<List<Pengurus>> snapshot,
    List<Pengurus> filtered,
  ) {
    if (snapshot.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 52,
                color: Color(0xFFEF4444),
              ),
              const SizedBox(height: 12),
              Text(
                'Gagal memuat data anggota',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${snapshot.error}',
                textAlign: TextAlign.center,
                style: GoogleFonts.lato(
                  fontSize: 13.5,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (snapshot.connectionState == ConnectionState.waiting &&
        !snapshot.hasData) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primaryBlue),
      );
    }

    if (filtered.isEmpty) {
      final isSearching = _searchQuery.trim().isNotEmpty;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBlue.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isSearching
                      ? Icons.search_off_rounded
                      : Icons.group_off_outlined,
                  size: 42,
                  color: AppTheme.primaryBlue,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isSearching
                    ? 'Anggota tidak ditemukan'
                    : 'Belum ada data anggota',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isSearching
                    ? 'Coba kata kunci lain untuk pencarian Anda.'
                    : widget.emptyMessage,
                textAlign: TextAlign.center,
                style: GoogleFonts.lato(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: filtered.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = filtered[index];
        return PengurusCard(
          pengurus: item,
          trailingActions: widget.trailingActionsBuilder?.call(item),
        );
      },
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onTap,
    this.accentColor = AppTheme.primaryBlue,
    this.isLoading = false,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onTap;
  final Color accentColor;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: accentColor.withValues(alpha: 0.25),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLoading)
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                    ),
                  )
                else
                  Icon(icon, size: 17, color: accentColor),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    color: AppTheme.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
