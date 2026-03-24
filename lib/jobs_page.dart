// jobs_page.dart
import 'package:flutter/material.dart';
import 'package:linkedout_v2/job_detail_page.dart';

/// A non-functional Jobs Page UI demonstrating a list of job recommendations.
class JobsPage extends StatefulWidget {
  final Function(String title, String company, String recruiter) onApply;
  final VoidCallback onGoHome;

  const JobsPage({
    super.key,
    required this.onApply,
    required this.onGoHome,
  });

  @override
  State<JobsPage> createState() => _JobsPageState();
}

class _JobsPageState extends State<JobsPage> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  late final List<Map<String, String>> _dummyJobs =
      List.generate(10, (index) {
    return {
      "title": index % 2 == 0 ? "Flutter Developer (Senior)" : "Product Manager",
      "company": index % 2 == 0 ? "Tech Solutions Inc." : "Global Corp",
      "location": "Manila, Philippines",
      "posted": "${index + 1}d ago",
      "type": "Full-time",
      "employer": index % 2 == 0 ? "Alice Guo" : "Bob Smith",
      "logoUrl":
          "https://upload.wikimedia.org/wikipedia/commons/thumb/7/74/Flutter_logo.svg/200px-Flutter_logo.svg.png",
      "description":
          "We are looking for an experienced professional to join our team. You will be working on cutting-edge technologies to build scalable applications. \n\nResponsibilities:\n- Develop new features\n- Fix bugs\n- Collaborate with the team",
      "requirements":
          "• 3+ years of experience\n• Proficiency in Dart/Flutter\n• Strong problem-solving skills",
    };
  });

  List<Map<String, String>> get _filteredJobs {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _dummyJobs;
    return _dummyJobs.where((job) {
      final title = (job['title'] ?? '').toLowerCase();
      final company = (job['company'] ?? '').toLowerCase();
      final location = (job['location'] ?? '').toLowerCase();
      final description = (job['description'] ?? '').toLowerCase();
      return title.contains(q) ||
          company.contains(q) ||
          location.contains(q) ||
          description.contains(q);
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Search Bar
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Search jobs or keywords',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.clear),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
            ),
          ),
        ),
        // Recommended for you header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Recommended for you",
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).textTheme.bodyLarge?.color)),
              Text("See all",
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        // Job List
        Expanded(
          child: _filteredJobs.isEmpty
              ? const Center(
                  child: Text(
                    "No jobs found for your search.",
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  itemCount: _filteredJobs.length,
                  itemBuilder: (context, index) {
                    final job = _filteredJobs[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      elevation: 2,
                      color: Theme.of(context).colorScheme.surface,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundImage: NetworkImage(job['logoUrl']!),
                          backgroundColor: Colors.transparent,
                        ),
                        title: Text(job['title']!,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(job['company']!),
                            Text(job['location']!,
                                style: const TextStyle(
                                    color: Colors.grey, fontSize: 12)),
                          ],
                        ),
                        trailing: Text(job['posted']!,
                            style: const TextStyle(
                                color: Colors.grey, fontSize: 12)),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => JobDetailPage(
                                job: job,
                                onApply: () => widget.onApply(
                                  job['title']!,
                                  job['company']!,
                                  job['employer']!,
                                ),
                                onGoHome: widget.onGoHome,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
